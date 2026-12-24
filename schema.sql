-- Glasagne database. Tables live in a schema the API cannot reach;
-- the page can only call the three functions below, each needing the secret code.
create schema if not exists glasagne;
revoke all on schema glasagne from public;
create table if not exists glasagne.books (
  id int generated always as identity primary key,
  code_hash text not null unique
);
create table if not exists glasagne.ratings (
  book_id int not null references glasagne.books(id) on delete cascade,
  id text not null check (id ~ '^l[a-z0-9]{5,30}$'),
  data jsonb not null check (jsonb_typeof(data) = 'object' and octet_length(data::text) < 6000),
  updated_at timestamptz not null default now(),
  primary key (book_id, id)
);
alter table glasagne.books enable row level security;
alter table glasagne.ratings enable row level security;

create or replace function glasagne.book(code text) returns int
language plpgsql stable set search_path = '' as $$
declare b int;
begin
  select k.id into b from glasagne.books k
   where k.code_hash = encode(sha256(convert_to(code, 'UTF8')), 'hex');
  if b is null then raise exception 'unknown code' using errcode = '28000'; end if;
  return b;
end $$;

create or replace function public.gl_list(code text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare b int := glasagne.book(code);
begin
  return (select coalesce(jsonb_object_agg(r.id, r.data), '{}'::jsonb) from glasagne.ratings r where r.book_id = b);
end $$;

create or replace function public.gl_save(code text, rid text, body jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare b int := glasagne.book(code);
begin
  if not exists (select 1 from glasagne.ratings r where r.book_id = b and r.id = rid)
     and (select count(*) from glasagne.ratings r where r.book_id = b) >= 2000 then
    raise exception 'full';
  end if;
  insert into glasagne.ratings (book_id, id, data) values (b, rid, body)
  on conflict (book_id, id) do update set data = excluded.data, updated_at = now();
end $$;

create or replace function public.gl_delete(code text, rid text) returns void
language plpgsql security definer set search_path = '' as $$
declare b int := glasagne.book(code);
begin
  delete from glasagne.ratings r where r.book_id = b and r.id = rid;
end $$;

revoke all on function glasagne.book(text) from public;
revoke all on function public.gl_list(text), public.gl_save(text, text, jsonb), public.gl_delete(text, text) from public, authenticated;
grant execute on function public.gl_list(text), public.gl_save(text, text, jsonb), public.gl_delete(text, text) to anon;
