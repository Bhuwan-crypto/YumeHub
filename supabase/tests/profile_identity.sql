begin;
insert into auth.users(id) values
 ('00000000-0000-4000-8000-000000000001'),
 ('00000000-0000-4000-8000-000000000002');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
do $$ begin
 update public.yume_profiles set display_name='Reader', birthday='2000-01-01',
 gender='Other', avatar_jpeg='/9j/AA==' where user_id=auth.uid();
 if not found then raise exception 'No owner profile'; end if;
 begin
 update public.yume_profiles set avatar_jpeg='invalid';
 raise exception 'Accepted invalid photo';
 exception when check_violation then null;
 end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
do $$ begin
 if exists(select from public.yume_profiles where display_name='Reader' or avatar_jpeg is not null or birthday is not null or gender is not null)
 then raise exception 'Private fields leaked'; end if;
 update public.yume_profiles set display_name='Wrong' where user_id<>auth.uid();
 if found then raise exception 'Other profile editable'; end if;
end $$;
rollback;
