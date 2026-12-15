-- 새 Supabase 프로젝트의 SQL Editor에서 한 번 실행합니다.
begin;
create schema if not exists private;
create table private.commute_settings (
 key_hash bytea primary key,
 walk_minutes integer not null check (walk_minutes>0),
 bus_minutes integer not null check (bus_minutes>0),
 target_time time not null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table private.commute_settings enable row level security;
revoke all on private.commute_settings from public, anon, authenticated;
create function public.commute_save(p_token text, walk integer, bus integer, target text)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if p_token is null or p_token !~ '^[a-f0-9]{64}$' or target !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
   raise exception 'invalid input';
 end if;
 insert into private.commute_settings(key_hash,walk_minutes,bus_minutes,target_time)
 values(sha256(decode(p_token,'hex')),walk,bus,target::time)
 on conflict(key_hash) do update set walk_minutes=excluded.walk_minutes,
 bus_minutes=excluded.bus_minutes,target_time=excluded.target_time,updated_at=now();
 return true;
end $$;
create function public.commute_load(p_token text)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('walk',walk_minutes,'bus',bus_minutes,'target',to_char(target_time,'HH24:MI'))
 from private.commute_settings
 where p_token ~ '^[a-f0-9]{64}$' and key_hash=sha256(decode(p_token,'hex'))
$$;
revoke all on function public.commute_save(text,integer,integer,text), public.commute_load(text) from public, authenticated;
grant execute on function public.commute_save(text,integer,integer,text), public.commute_load(text) to anon;
commit;
