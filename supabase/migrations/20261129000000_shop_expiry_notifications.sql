create table public.shop_expiry_notifications (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.shop_items(id),
  recipient uuid not null references public.profiles(id),
  recipient_role text not null check (recipient_role in ('buyer', 'performer')),
  title text not null,
  amount integer not null,
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (item_id, recipient_role)
);

alter table public.shop_expiry_notifications enable row level security;
revoke all on public.shop_expiry_notifications from public, anon, authenticated;
grant select on public.shop_expiry_notifications to service_role;
grant update (sent_at) on public.shop_expiry_notifications to service_role;

create index shop_expiry_notifications_pending on public.shop_expiry_notifications (created_at) where sent_at is null;

create function public.queue_shop_expiry_notifications()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.shop_expiry_notifications (item_id, recipient, recipient_role, title, amount)
  values (
    new.id, case when new.kind = 'offer' then new.partner_id else new.creator_id end,
    'buyer', new.title, new.price
  ), (
    new.id, case when new.kind = 'offer' then new.creator_id else new.partner_id end,
    'performer', new.title, 5000
  ) on conflict (item_id, recipient_role) do nothing;
  return new;
end;
$$;

revoke all on function public.queue_shop_expiry_notifications() from public, anon, authenticated;
create trigger queue_shop_expiry_notifications after update of status on public.shop_items
for each row when (old.status = 'accepted' and new.status = 'expired')
execute function public.queue_shop_expiry_notifications();
