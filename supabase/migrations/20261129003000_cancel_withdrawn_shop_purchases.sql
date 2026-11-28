alter table public.shop_items
  add column cancelled_at timestamptz,
  drop constraint shop_items_status_check,
  add constraint shop_items_status_check
    check (status in ('open', 'proposed', 'accepted', 'completed', 'withdrawn', 'expired', 'cancelled'));

create function public.cancel_withdrawn_shop_purchases(p_listing_id uuid default null)
returns void language sql security definer set search_path = ''
as $$
  with cancelled as (
    update public.shop_items as purchase
    set status = 'cancelled', cancelled_at = statement_timestamp()
    from public.shop_items as listing
    where purchase.source_item_id = listing.id and purchase.status = 'accepted'
      and listing.status = 'withdrawn'
      and (p_listing_id is null or listing.id = p_listing_id)
    returning case when purchase.kind = 'offer' then purchase.partner_id else purchase.creator_id end as buyer,
      purchase.price
  ), refunds as (
    select buyer, sum(price) as amount from cancelled group by buyer
  )
  update public.profiles as profile
  set credit = profile.credit + refunds.amount
  from refunds where profile.id = refunds.buyer
$$;

create function public.on_shop_listing_withdrawn()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform public.cancel_withdrawn_shop_purchases(new.id);
  return new;
end;
$$;

revoke all on function public.cancel_withdrawn_shop_purchases(uuid), public.on_shop_listing_withdrawn()
from public, anon, authenticated;

create trigger cancel_shop_purchases_after_withdrawal
after update of status on public.shop_items
for each row
when (new.status = 'withdrawn' and old.status is distinct from new.status and new.source_item_id is null)
execute function public.on_shop_listing_withdrawn();

-- Refund only open purchases. Status makes the sweep safe to repeat.
select public.cancel_withdrawn_shop_purchases();
