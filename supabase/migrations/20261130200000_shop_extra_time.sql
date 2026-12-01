alter table public.shop_items
  add column extra_time_requested_at timestamptz;

create function public.request_shop_extra_time(p_item_id uuid)
returns table (title text, recipient uuid)
language sql
security definer
set search_path = ''
as $$
  update public.shop_items as purchase
  set due_at = purchase.due_at + interval '720 hours',
      extra_time_requested_at = clock_timestamp()
  where purchase.id = p_item_id
    and purchase.source_item_id is not null
    and purchase.status = 'accepted'
    and purchase.kind in ('offer', 'request')
    and purchase.due_at > clock_timestamp()
    and purchase.extra_time_requested_at is null
    and auth.uid() = case when purchase.kind = 'offer' then purchase.creator_id else purchase.partner_id end
  returning purchase.title,
    case when purchase.kind = 'offer' then purchase.partner_id else purchase.creator_id end;
$$;

revoke all on function public.request_shop_extra_time(uuid) from public, anon, authenticated;
grant execute on function public.request_shop_extra_time(uuid) to authenticated;
