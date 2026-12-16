-- Only the signed-in user's RPC may submit a single answer per UTC day.
create schema if not exists yume_climb;
revoke all on schema yume_climb from public, anon, authenticated;
create table yume_climb.rules(
 id boolean primary key default true check(id),
 quiz int not null default 25 check(quiz between 1 and 100),
 weekly int not null default 150 check(weekly between 1 and 500),
 step int not null default 100 check(step between 50 and 5000)
);
insert into yume_climb.rules default values;
create table yume_climb.questions(
 id int generated always as identity primary key,
 prompt text not null, options text[] not null check(cardinality(options)=3),
 correct int not null check(correct between 0 and 2)
);
insert into yume_climb.questions(prompt,options,correct) values
('Which instrument does Kousei play in Your Lie in April?',array['Violin','Piano','Flute'],1),
('What sport is central to Haikyu!!?',array['Volleyball','Tennis','Baseball'],0),
('Which studio produced Spirited Away?',array['Bones','MAPPA','Studio Ghibli'],2),
('In One Piece, who is the navigator of the Straw Hats?',array['Robin','Nami','Chopper'],1),
('What does OST stand for?',array['Original soundtrack','Opening scene trailer','Official screen test'],0),
('Which game features the kingdom of Hyrule?',array['Final Fantasy','Persona','The Legend of Zelda'],2),
('In Death Note, what does Ryuk love to eat?',array['Apples','Ramen','Rice cakes'],0),
('What is the name of the train in the Demon Slayer film?',array['Sunrise','Mugen','Sakura'],1),
('Which country is the origin of manhwa?',array['Japan','China','Korea'],2),
('Which group released Dynamite in 2020?',array['BTS','EXO','SHINee'],0),
('In Spy x Family, who can read minds?',array['Loid','Anya','Yor'],1),
('Which creature is Totoro in My Neighbor Totoro?',array['A robot','A dragon','A forest spirit'],2),
('What sport is featured in Blue Lock?',array['Football','Cricket','Rugby'],0),
('Who directed Your Name?',array['Hayao Miyazaki','Makoto Shinkai','Satoshi Kon'],1);
create table yume_climb.ledger(
 owner uuid references auth.users(id) on delete cascade,
 event text check(event in ('quiz','weekly')), day date,
 xp int not null check(xp between 0 and 500),
 primary key(owner,event,day)
);
alter table yume_climb.ledger enable row level security;
revoke all on all tables in schema yume_climb from public,anon,authenticated;
create function public.everest_journey(p_day date default null,p_choice int default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 u uuid:=auth.uid();
 d date:=(statement_timestamp() at time zone 'UTC')::date;
 mon date:=d-(extract(isodow from d)::int-1);
 q yume_climb.questions%rowtype;
 r yume_climb.rules%rowtype;
 wins int; result int; total bigint; recent jsonb;
begin
 if u is null then raise exception 'Sign in required'; end if;
 select * into strict r from yume_climb.rules;
 select * into strict q from yume_climb.questions order by id
 offset (abs(d-date '2026-01-01') % (select count(*) from yume_climb.questions)) limit 1;
 if p_choice is not null then
  if p_day is distinct from d or p_choice not between 0 and 2 then raise exception 'Refresh the daily quiz'; end if;
  insert into yume_climb.ledger values(u,'quiz',d,case when p_choice=q.correct then r.quiz else 0 end)
  on conflict do nothing;
 end if;
 select count(*) into wins from yume_climb.ledger where owner=u and event='quiz' and xp>0 and day between mon and d;
 if wins>=3 and p_choice is not null then
  insert into yume_climb.ledger values(u,'weekly',mon,r.weekly) on conflict do nothing;
 end if;
 select xp into result from yume_climb.ledger where owner=u and event='quiz' and day=d;
 select coalesce(sum(xp),0) into total from yume_climb.ledger where owner=u;
 select coalesce(jsonb_agg(h),'[]') into recent from
 (select day,event,xp from yume_climb.ledger where owner=u and xp>0 order by day desc,event desc limit 20) h;
 return jsonb_build_object('day',d,'prompt',q.prompt,'options',q.options,'result',result,
 'wins',wins,'xp',total,'step',r.step,'quiz',r.quiz,'weekly',r.weekly,'history',recent);
end;
$$;
revoke all on function public.everest_journey(date,int) from public,anon;
grant execute on function public.everest_journey(date,int) to authenticated;
