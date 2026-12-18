create or replace function public.assign_member_number()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if new.role::text = 'customer' then
    if tg_op = 'INSERT' then
      new.member_number := public.generate_member_number();
    elsif old.role::text <> 'customer' then
      new.member_number := public.generate_member_number();
    elsif old.member_number is null or btrim(old.member_number) = '' then
      new.member_number := public.generate_member_number();
    else
      new.member_number := old.member_number;
    end if;
  end if;
  return new;
end;
$$;
