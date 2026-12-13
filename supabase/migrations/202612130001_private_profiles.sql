begin;
create table public.yume_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  username text unique check (username ~ '^[a-z0-9_]{3,30}$'),
  biography text not null default '' check (char_length(biography) <= 500),
  created_at timestamptz not null default now()
);
alter table public.yume_profiles enable row level security;
revoke all on public.yume_profiles from public, anon, authenticated;
grant select, update (username, biography) on public.yume_profiles to authenticated;
create policy read_own_profile on public.yume_profiles for select to authenticated
  using ((select auth.uid()) = user_id);
create policy change_own_profile on public.yume_profiles for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create function public.yume_create_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.yume_profiles(user_id) values (new.id) on conflict do nothing;
  return new;
end;
$$;
revoke execute on function public.yume_create_profile() from public, anon, authenticated;
create trigger yume_after_signup after insert on auth.users
  for each row execute function public.yume_create_profile();
insert into public.yume_profiles(user_id) select id from auth.users on conflict do nothing;
commit;
