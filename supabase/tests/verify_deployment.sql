-- Read-only verification for the target database. No profile values are returned.
select
  c.relrowsecurity as rls_enabled,
  (select count(*) from pg_policies
    where schemaname = 'public' and tablename = 'yume_profiles'
    and policyname in ('read_own_profile','change_own_profile')) as expected_policies,
  not has_table_privilege('anon', c.oid, 'SELECT') as anonymous_reads_denied,
  has_column_privilege('authenticated', c.oid, 'username', 'UPDATE')
    and has_column_privilege('authenticated', c.oid, 'biography', 'UPDATE')
    and not has_column_privilege('authenticated', c.oid, 'user_id', 'UPDATE') as update_columns_correct,
  exists (select 1 from pg_trigger
    where tgrelid = 'auth.users'::regclass and tgname = 'yume_after_signup'
    and tgenabled in ('O','A')) as signup_trigger,
  not exists (select 1 from auth.users as u
    left join public.yume_profiles as p on p.user_id = u.id
    where p.user_id is null) as profiles_backfilled
from pg_class as c
where c.oid = 'public.yume_profiles'::regclass;
