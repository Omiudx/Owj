-- OWJ Orders - Supabase setup. Run once in: Supabase > SQL Editor > New query
-- 1) Change CHANGE-THIS-LONG-SECRET below to your own long secret ("access key").
-- 2) Click Run.

create table if not exists public.owj_data (
  k text primary key,
  v jsonb not null,
  updated timestamptz not null default now()
);
create table if not exists public.owj_secret (id int primary key, val text not null);

alter table public.owj_data enable row level security;
alter table public.owj_secret enable row level security;
revoke all on public.owj_data from anon, authenticated;
revoke all on public.owj_secret from anon, authenticated;

insert into public.owj_secret(id, val) values (1, 'Omiudx@@1382')
on conflict (id) do update set val = excluded.val;

create or replace function public.owj_chk(s text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if s is null or s <> (select val from public.owj_secret where id = 1) then
    raise exception 'denied' using errcode = '42501';
  end if;
end $$;
revoke all on function public.owj_chk(text) from public, anon, authenticated;

create or replace function public.owj_list(s text, light boolean default true)
returns table(rk text, rv jsonb)
language plpgsql security definer set search_path = public as $$
begin
  perform public.owj_chk(s);
  return query select d.k, d.v from public.owj_data d
    where (not light) or d.k not like 'sk\_%';
end $$;

create or replace function public.owj_get(s text, kk text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform public.owj_chk(s);
  return (select d.v from public.owj_data d where d.k = kk);
end $$;

create or replace function public.owj_put(s text, kk text, val jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform public.owj_chk(s);
  insert into public.owj_data(k, v) values (kk, val)
  on conflict (k) do update set v = excluded.v, updated = now();
end $$;

create or replace function public.owj_del(s text, id text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform public.owj_chk(s);
  delete from public.owj_data where k in ('o_' || id, 'sk_' || id);
end $$;

grant execute on function public.owj_list(text, boolean), public.owj_get(text, text),
  public.owj_put(text, text, jsonb), public.owj_del(text, text) to anon, authenticated;
