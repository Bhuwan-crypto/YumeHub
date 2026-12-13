-- Disposable local database only. All fixtures roll back.
begin;
insert into auth.users(id) values
 ('00000000-0000-4000-8000-000000000001'),
 ('00000000-0000-4000-8000-000000000002');
set local role anon;
do $$ begin
 perform 1 from public.yume_profiles;
 raise exception 'anonymous access allowed';
exception when insufficient_privilege then null;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
do $$ begin
 if (select count(*) from public.yume_profiles) <> 1 then raise exception 'wrong visibility'; end if;
 update public.yume_profiles set username='tester_one' where user_id=auth.uid();
 if not found then raise exception 'cannot update own profile'; end if;
 update public.yume_profiles set biography='unexpected' where user_id<>auth.uid();
 if found then raise exception 'cross-account write'; end if;
 begin
   update public.yume_profiles set user_id=gen_random_uuid();
   raise exception 'ownership change permitted';
 exception when insufficient_privilege then null;
 end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
do $$ begin
 if (select count(*) from public.yume_profiles) <> 1 or
    not exists(select 1 from public.yume_profiles where user_id=auth.uid() and biography='') then
   raise exception 'second account isolation failed';
 end if;
 begin
   update public.yume_profiles set username='tester_one';
   raise exception 'duplicate username permitted';
 exception when unique_violation then null;
 end;
end $$;
rollback;
