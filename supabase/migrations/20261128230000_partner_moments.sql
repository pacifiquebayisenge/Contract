create table public.partner_moments (
  id uuid primary key default gen_random_uuid(),
  author uuid not null references public.profiles(id),
  partner uuid not null references public.profiles(id),
  kind text not null check (kind in ('letter', 'joke', 'mission', 'photos')),
  title text not null check (char_length(title) between 1 and 100),
  detail text check (char_length(detail) <= 3000),
  unlock_at timestamptz,
  author_photo text,
  partner_photo text,
  created_at timestamptz not null default now(),
  check (author <> partner)
);

alter table public.partner_moments enable row level security;
revoke all on public.partner_moments from public, anon, authenticated;

create function public.create_partner_moment(
  p_partner uuid, p_kind text, p_title text, p_detail text, p_unlock_at timestamptz
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  result uuid;
begin
  if caller is null or p_partner is null or p_partner = caller
    or not exists (select 1 from public.profiles where id = p_partner) then
    raise exception 'A partner is required';
  end if;
  if p_kind in ('letter', 'joke', 'mission') and nullif(trim(p_detail), '') is null then
    raise exception 'Add your text first';
  end if;
  if p_kind = 'letter' and (p_unlock_at is null or p_unlock_at <= now()) then
    raise exception 'Choose a future opening date';
  end if;

  insert into public.partner_moments (author, partner, kind, title, detail, unlock_at)
  values (caller, p_partner, p_kind, trim(p_title), case when p_kind <> 'photos' then trim(p_detail) end,
    case when p_kind = 'letter' then p_unlock_at end)
  returning id into result;
  return result;
end;
$$;

create function public.list_partner_moments(p_kind text, p_before timestamptz default 'infinity', p_before_id uuid default 'ffffffff-ffff-ffff-ffff-ffffffffffff')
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
  order by m.created_at desc, m.id desc limit 10
$$;

create function public.submit_partner_moment_photo(p_id uuid, p_photo text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if p_photo is null or char_length(p_photo) > 240000
    or p_photo !~ '^data:image/jpeg;base64,[A-Za-z0-9+/]+={0,2}$' then
    raise exception 'Invalid photo';
  end if;
  update public.partner_moments
  set author_photo = case when auth.uid() = author then p_photo else author_photo end,
      partner_photo = case when auth.uid() = partner then p_photo else partner_photo end
  where id = p_id and (
    (kind = 'photos' and auth.uid() = author and author_photo is null)
    or (kind in ('photos', 'mission') and auth.uid() = partner and partner_photo is null)
  );
  if not found then raise exception 'This photo can no longer be submitted'; end if;
end;
$$;

revoke all on function public.create_partner_moment(uuid, text, text, text, timestamptz),
  public.list_partner_moments(text, timestamptz, uuid), public.submit_partner_moment_photo(uuid, text)
  from public, anon, authenticated;
grant execute on function public.create_partner_moment(uuid, text, text, text, timestamptz),
  public.list_partner_moments(text, timestamptz, uuid), public.submit_partner_moment_photo(uuid, text)
  to authenticated;
