-- Change badge eligibility only. Keep credits, history and previously awarded badges.
create or replace function public.everest_tracking() returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  payload jsonb := yume_climb.everest_tracking();
  u uuid := auth.uid();
begin
  insert into yume_climb.badges(owner,camp)
    select u,camp from (values
      (0,500),(1,3000),(2,12000),(3,32000),(4,62000),(5,100000)
    ) route(camp,goal)
    where (payload->>'xp')::bigint >= goal
    on conflict do nothing;
  return payload || jsonb_build_object(
    'curve_version',2,
    'badges',coalesce((select jsonb_agg(camp order by camp)
                       from yume_climb.badges where owner=u),'[]'::jsonb));
end;
$$;
revoke all on function public.everest_tracking() from public,anon;
grant execute on function public.everest_tracking() to authenticated;
