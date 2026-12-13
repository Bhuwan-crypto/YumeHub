begin;
insert into auth.users(id) values
 ('00000000-0000-4000-8000-000000000001'),
 ('00000000-0000-4000-8000-000000000002');
set local role anon;
do $$ begin
 perform 1 from public.yume_libraries;
 raise exception 'Anonymous read allowed';
exception when insufficient_privilege then null;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
insert into public.yume_libraries(user_id,entries) values(auth.uid(),'[]') returning revision;
do $$ begin
 insert into public.yume_libraries(user_id,entries) values('00000000-0000-4000-8000-000000000002','[]');
 raise exception 'Forged owner accepted';
exception when insufficient_privilege then null;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
do $$ begin
 if exists(select from public.yume_libraries) then raise exception 'Other library visible'; end if;
 update public.yume_libraries set entries='[]';
 if found then raise exception 'Other library writable'; end if;
 insert into public.yume_libraries(user_id,entries) values(auth.uid(),'[]');
 update public.yume_libraries set entries='[{}]' where revision=1;
 if not found or (select revision from public.yume_libraries)<>2 then raise exception 'Bad revision'; end if;
 update public.yume_libraries set entries='[]' where revision=1;
 if found then raise exception 'Stale update accepted'; end if;
end $$;
rollback;
