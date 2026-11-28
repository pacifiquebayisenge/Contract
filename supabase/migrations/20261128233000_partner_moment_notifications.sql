drop function public.list_partner_moments(text, timestamptz, uuid);

create function public.list_partner_moments(p_kind text, p_before timestamptz default 'infinity', p_before_id uuid default 'ffffffff-ffff-ffff-ffff-ffffffffffff', p_focus uuid default null)
returns table (
  id uuid, author uuid, partner uuid, title text, detail text, unlock_at timestamptz,
  author_photo text, partner_photo text, created_at timestamptz
) language sql stable security definer set search_path = ''
as $$
  select m.id, m.author, m.partner, m.title,
    case when auth.uid() = m.author or m.kind = 'joke'
      or (m.kind = 'letter' and m.unlock_at <= now())
      or (m.kind = 'mission' and m.partner_photo is not null) then m.detail end,
    m.unlock_at,
    case when auth.uid() = m.author or m.partner_photo is not null then m.author_photo end,
    case when m.kind = 'mission' or auth.uid() = m.partner or m.author_photo is not null then m.partner_photo end,
    m.created_at
  from public.partner_moments m
  where auth.uid() in (m.author, m.partner) and m.kind = p_kind
    and (m.created_at, m.id) < (p_before, p_before_id)
  order by (m.id is not distinct from p_focus) desc, m.created_at desc, m.id desc limit 10
$$;

revoke all on function public.list_partner_moments(text, timestamptz, uuid, uuid) from public, anon, authenticated;
grant execute on function public.list_partner_moments(text, timestamptz, uuid, uuid) to authenticated;

create table public.partner_moment_notification_claims (
  moment_id uuid not null references public.partner_moments(id) on delete cascade,
  actor uuid not null references public.profiles(id),
  action text not null,
  primary key (moment_id, actor, action)
);
alter table public.partner_moment_notification_claims enable row level security;
revoke all on public.partner_moment_notification_claims from public, anon, authenticated;

create function public.claim_partner_moment_notification(p_id uuid, p_action text)
returns table (kind text, recipient uuid)
language sql security definer set search_path = ''
as $$
  with candidate as (
    select m.id, m.kind, case when auth.uid() = m.author then m.partner else m.author end as recipient
    from public.partner_moments m
    where m.id = p_id and (
      (p_action = 'created' and auth.uid() = m.author)
      or (p_action = 'responded' and (
        (m.kind in ('mission', 'photos') and auth.uid() = m.partner and m.partner_photo is not null)
        or (m.kind = 'photos' and auth.uid() = m.author and m.author_photo is not null)
      ))
    )
  ), claimed as (
    insert into public.partner_moment_notification_claims (moment_id, actor, action)
    select c.id, auth.uid(), p_action from candidate c
    on conflict do nothing
    returning moment_id
  )
  select c.kind, c.recipient from candidate c join claimed on claimed.moment_id = c.id
$$;
revoke all on function public.claim_partner_moment_notification(uuid, text) from public, anon, authenticated;
grant execute on function public.claim_partner_moment_notification(uuid, text) to authenticated;
