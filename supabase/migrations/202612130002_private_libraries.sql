create table public.yume_libraries (
  user_id uuid primary key references auth.users(id) on delete cascade,
  revision bigint not null default 1,
  entries jsonb not null check (jsonb_typeof(entries)='array'),
  updated_at timestamptz not null default now()
);
alter table public.yume_libraries enable row level security;
revoke all on public.yume_libraries from public, anon, authenticated;
grant select, insert(user_id,entries), update(entries) on public.yume_libraries to authenticated;
create policy library_read on public.yume_libraries for select to authenticated
  using ((select auth.uid())=user_id);
create policy library_create on public.yume_libraries for insert to authenticated
  with check ((select auth.uid())=user_id);
create policy library_update on public.yume_libraries for update to authenticated
  using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);

create function public.yume_library_revision() returns trigger language plpgsql
set search_path='' as $$
begin
  new.revision := old.revision + 1;
  new.updated_at := now();
  return new;
end;
$$;
revoke all on function public.yume_library_revision() from public, anon, authenticated;
create trigger advance_library_revision before update on public.yume_libraries
for each row execute function public.yume_library_revision();
