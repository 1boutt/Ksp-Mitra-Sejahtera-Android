alter table public.customer_verifications
  add column if not exists gender text not null default '',
  add column if not exists religion text not null default '',
  add column if not exists education text not null default '';

alter table public.profiles
  add column if not exists member_number text;

create unique index if not exists profiles_member_number_unique
  on public.profiles (member_number)
  where member_number is not null;

create or replace function public.generate_member_number()
returns text
language plpgsql
set search_path = public, pg_temp
as $$
declare
  candidate text;
begin
  loop
    candidate := (1000000 + floor(random() * 9000000)::integer)::text;
    exit when not exists (
      select 1 from public.profiles p where p.member_number = candidate
    );
  end loop;
  return candidate;
end;
$$;

create or replace function public.assign_member_number()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if new.role::text = 'customer'
     and (new.member_number is null or btrim(new.member_number) = '') then
    new.member_number := public.generate_member_number();
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_assign_member_number on public.profiles;
create trigger profiles_assign_member_number
before insert or update of member_number, role on public.profiles
for each row execute function public.assign_member_number();

update public.profiles
set member_number = null
where role::text = 'customer'
  and (member_number is null or btrim(member_number) = '');
