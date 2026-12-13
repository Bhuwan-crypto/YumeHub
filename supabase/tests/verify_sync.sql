select to_regclass('public.yume_libraries') as library_table,
  exists(select from supabase_migrations.schema_migrations where version='202612130002') as applied,
  (select relrowsecurity from pg_class where oid=to_regclass('public.yume_libraries')) as rls,
  (select count(*) from pg_policies where schemaname='public' and tablename='yume_libraries') as policies;
