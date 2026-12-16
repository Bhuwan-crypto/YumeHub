-- Preserve every previously confirmed checkpoint when upgrading the XP curve.
create table yume_climb.badges(
 owner uuid references auth.users(id) on delete cascade,
 camp int check(camp between 0 and 5),
 earned_at timestamptz not null default now(),
 primary key(owner,camp)
);
alter table yume_climb.badges enable row level security;
revoke all on yume_climb.badges from public,anon,authenticated;

insert into yume_climb.badges(owner,camp)
 select credits.owner,route.camp
 from (select owner,sum(xp) xp from yume_climb.credits group by owner) credits
 cross join yume_climb.rules r
 cross join (values (0,1),(1,10),(2,25),(3,50),(4,75),(5,100)) route(camp,lvl)
 where credits.xp >= (route.lvl-1)*r.step;

-- The base level cost goes from 100 to 150. Each subsequent level needs 5 more.
update yume_climb.rules set step=least(step+50,5000);
alter function public.everest_tracking() set schema yume_climb;
revoke all on function yume_climb.everest_tracking() from public,anon,authenticated;
create function public.everest_tracking() returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 payload jsonb:=yume_climb.everest_tracking();
 u uuid:=auth.uid();
begin
 insert into yume_climb.badges(owner,camp)
 select u,camp from (values (0,1),(1,10),(2,25),(3,50),(4,75),(5,100)) route(camp,lvl)
 where (payload->>'xp')::bigint >= (lvl-1)*(payload->>'step')::int+5*(lvl-1)*(lvl-2)/2
 on conflict do nothing;
 return payload||jsonb_build_object('badges',(select jsonb_agg(camp order by camp) from yume_climb.badges where owner=u));
end;
$$;
revoke all on function public.everest_tracking() from public,anon;
grant execute on function public.everest_tracking() to authenticated;
