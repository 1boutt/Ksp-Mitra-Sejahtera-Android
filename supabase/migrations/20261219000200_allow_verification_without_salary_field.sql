alter table public.customer_verifications
  drop constraint if exists customer_verifications_monthly_salary_check;
alter table public.customer_verifications
  add constraint customer_verifications_monthly_salary_check
  check (monthly_salary >= 0);
