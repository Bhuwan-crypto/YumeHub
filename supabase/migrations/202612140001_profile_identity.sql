begin;
alter table public.yume_profiles
 add column display_name text not null default '' check (char_length(display_name)<=40),
 add column gender text check (gender in ('Woman','Man','Non-binary','Other')),
 add column birthday date check (birthday between date '1900-01-01' and (current_date+1)),
 add column avatar_jpeg text check (length(avatar_jpeg) between 8 and 131072 and left(avatar_jpeg,4)='/9j/' and avatar_jpeg ~ '^[A-Za-z0-9+/]+={0,2}$' and length(avatar_jpeg)%4=0);
grant update(display_name,gender,birthday,avatar_jpeg) on public.yume_profiles to authenticated;
commit;
