alter table public.shop_items
  alter column price drop not null,
  add column due_at timestamptz,
  add column expired_at timestamptz,
  add column last_ping_at timestamptz,
  add column last_reminder_at timestamptz,
  drop constraint shop_items_status_check,
  add constraint shop_items_status_check
    check (status in ('open', 'proposed', 'accepted', 'completed', 'withdrawn', 'expired'));

revoke insert (price), update (price) on public.shop_items from authenticated;

create index shop_items_fulfillment_due on public.shop_items (due_at)
where status = 'accepted';

create function public.guard_shop_fulfillment()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.status = 'accepted' and old.status <> 'accepted' then
    if new.source_item_id is null or new.price is null then
      raise exception 'Set a price before purchasing this item';
    end if;
    new.due_at := new.accepted_at + interval '720 hours';
  end if;
  if old.status = 'accepted' and new.status = 'completed'
    and old.due_at <= clock_timestamp() then
    raise exception 'The deadline for this purchase has passed';
  end if;
  return new;
end;
$$;

create trigger guard_shop_fulfillment before update on public.shop_items
for each row execute function public.guard_shop_fulfillment();

create function public.set_shop_price(p_item_id uuid, p_price integer)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if p_price is null or p_price not between 1 and 100000 then
    raise exception 'Enter a price between 1 and 100000';
  end if;
  update public.shop_items set price = p_price
  where id = p_item_id and source_item_id is null and status = 'open' and partner_id = auth.uid();
  if not found then raise exception 'This item is unavailable for pricing'; end if;
end;
$$;

create function public.claim_shop_ping(p_item_id uuid)
returns boolean language plpgsql security definer set search_path = ''
as $$
begin
  update public.shop_items set last_ping_at = statement_timestamp()
  where id = p_item_id and status = 'accepted'
    and auth.uid() = case when kind = 'offer' then partner_id else creator_id end
    and (due_at is null or due_at > statement_timestamp())
    and (last_ping_at is null or last_ping_at <= statement_timestamp() - interval '24 hours');
  return found;
end;
$$;

create function public.process_shop_fulfillment()
returns table (recipient uuid, pending bigint)
language plpgsql security definer set search_path = ''
as $$
begin
  -- Serialize jobs so retries cannot charge the same purchase twice.
  perform pg_advisory_xact_lock(187761, 30);
  with expired as (
    update public.shop_items set status = 'expired', expired_at = statement_timestamp()
    where status = 'accepted' and due_at <= statement_timestamp()
    returning kind, creator_id, partner_id, price
  ), changes as (
    select case when kind = 'offer' then partner_id else creator_id end as profile_id, price as delta from expired
    union all
    select case when kind = 'offer' then creator_id else partner_id end, -5000 from expired
  ), totals as (
    select profile_id, sum(delta) as delta from changes group by profile_id
  )
  update public.profiles as profile set credit = profile.credit + totals.delta
  from totals where profile.id = totals.profile_id;

  return query
  with reminded as (
    update public.shop_items set last_reminder_at = statement_timestamp()
    where status = 'accepted' and accepted_at is not null
      and coalesce(last_reminder_at, accepted_at) <= statement_timestamp() - interval '168 hours'
    returning case when kind = 'offer' then creator_id else partner_id end as performer
  )
  select performer, count(*) from reminded group by performer;
end;
$$;

revoke all on function public.set_shop_price(uuid, integer), public.claim_shop_ping(uuid),
  public.process_shop_fulfillment() from public, anon, authenticated;
grant execute on function public.set_shop_price(uuid, integer), public.claim_shop_ping(uuid) to authenticated;
grant execute on function public.process_shop_fulfillment() to service_role;
