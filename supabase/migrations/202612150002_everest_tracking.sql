-- Retire quiz submissions. Keep old records private for audit only.
drop function if exists public.everest_journey(date,int);
create table yume_climb.progress (
 owner uuid references auth.users(id) on delete cascade,
 title_id text not null, units int not null, bonus int not null,
 primary key(owner,title_id)
);
create table yume_climb.credits (
 owner uuid references auth.users(id) on delete cascade,
 revision bigint, credited_at timestamptz default now(),
 xp int not null check(xp>0), primary key(owner,revision,credited_at)
);
alter table yume_climb.progress enable row level security;
alter table yume_climb.credits enable row level security;
revoke all on yume_climb.progress,yume_climb.credits from public,anon,authenticated;

-- The only input is the authenticated user's own versioned library.
create function public.everest_tracking() returns jsonb language plpgsql security definer set search_path='' as $$
declare
 u uuid:=auth.uid(); rev bigint; items jsonb; earned int; total bigint; amount int; ceiling int;
begin
 if u is null then raise exception 'Sign in required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text,42));
 select revision,entries into rev,items from public.yume_libraries where user_id=u;
 select step into amount from yume_climb.rules;
 if rev is not null and not exists(select from yume_climb.credits where owner=u and revision=rev and credited_at>=date_trunc('day',now(),'UTC')) then
  with raw as (
   select x#>>'{title,id}' as id, x#>>'{title,kind}' as kind,
    case when x->>'progress' ~ '^[0-9]{1,7}$' then (x->>'progress')::int else 0 end as count,
    case when x#>>'{title,total}' ~ '^[1-9][0-9]{0,6}$' then (x#>>'{title,total}')::int end as size,
    x->>'status'='Completed' as done
   from jsonb_array_elements(items) as x
   where length(x#>>'{title,id}') between 1 and 256
  ), scores as (
    select id,max(case when kind in ('Manga','Manhwa') then 5*least(count,size,2000)
        when kind in ('Anime','TV Series','K-Drama') then 10*least(count,size,1000) else 0 end) as units,
    max(case when done and kind='Movies' and count>=1 then 50
       when done and kind='Games' then 100
       when done and kind in ('Anime','TV Series','K-Drama') and count>0 and (size is null or count>=size) then 100 else 0 end) as bonus
    from raw group by id
  ), changes as (
   insert into yume_climb.progress as old(owner,title_id,units,bonus)
   select u,id,units,bonus from scores where units+bonus>0
   on conflict(owner,title_id) do update set units=greatest(old.units,excluded.units),bonus=greatest(old.bonus,excluded.bonus)
   where old.units<excluded.units or old.bonus<excluded.bonus
   returning 1
  ) select count(*) into earned from changes;
  select 3000-coalesce(sum(xp),0) into ceiling from yume_climb.credits
   where owner=u and credited_at>=date_trunc('day',now(),'UTC');
  select least(ceiling,coalesce(sum(units+bonus),0)-(select coalesce(sum(xp),0) from yume_climb.credits where owner=u)) into earned
  from yume_climb.progress where owner=u;
  if earned>0 then insert into yume_climb.credits(owner,revision,xp) values(u,rev,earned); end if;
 end if;
 select coalesce(sum(xp),0) into total from yume_climb.credits where owner=u;
 return jsonb_build_object('xp',total,'step',amount,'history',(
  select coalesce(jsonb_agg(h),'[]') from (select credited_at as at,xp from yume_climb.credits where owner=u order by credited_at desc limit 20) h));
end;
$$;
revoke all on function public.everest_tracking() from public,anon;
grant execute on function public.everest_tracking() to authenticated;
