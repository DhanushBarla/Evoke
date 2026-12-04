-- Hiring Prospects Tracker — Open roles (job openings)
-- Run in Supabase: SQL Editor > (role: postgres) > New query > paste ALL of this > Run
-- Needs the v2 schema (schema.sql), which has the departments table.
-- Safe to run again.

-- ============ Table ============
create table if not exists public.job_openings (
  id uuid primary key default gen_random_uuid(),
  title text not null check (btrim(title) <> ''),
  department text not null references public.departments(name) on update cascade,
  positions int not null default 1 check (positions between 1 and 500),
  location text,
  description text,
  status text not null default 'Open' check (status in ('Open', 'Closed')),
  created_by uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  closed_at timestamptz
);

-- The same role can't be open twice in one department (closed copies are fine)
create unique index if not exists job_openings_one_open
  on public.job_openings (lower(btrim(title)), department) where status = 'Open';

-- ============ Closed date is set by the database ============
create or replace function public.job_openings_closed_at() returns trigger language plpgsql as $$
begin
  if new.status = 'Closed' and (tg_op = 'INSERT' or old.status is distinct from 'Closed') then
    new.closed_at := now();
  elsif new.status = 'Open' then
    new.closed_at := null;
  end if;
  return new;
end $$;
drop trigger if exists job_openings_closed_at on public.job_openings;
create trigger job_openings_closed_at before insert or update on public.job_openings
  for each row execute function public.job_openings_closed_at();

-- ============ Permissions: HR only; roles are closed, never deleted ============
revoke all on public.job_openings from anon;
revoke insert, update, delete on public.job_openings from authenticated;
grant select on public.job_openings to authenticated;
grant insert (title, department, positions, location, description, status) on public.job_openings to authenticated;
grant update (title, department, positions, location, description, status) on public.job_openings to authenticated;

alter table public.job_openings enable row level security;
drop policy if exists "hr reads openings" on public.job_openings;
drop policy if exists "hr adds openings" on public.job_openings;
drop policy if exists "hr edits openings" on public.job_openings;
create policy "hr reads openings" on public.job_openings for select to authenticated
  using ((select public.is_hr()));
create policy "hr adds openings" on public.job_openings for insert to authenticated
  with check ((select public.is_hr()));
create policy "hr edits openings" on public.job_openings for update to authenticated
  using ((select public.is_hr())) with check ((select public.is_hr()));

-- ============ Demo roles (matches the demo prospects; skip if you don't want them) ============
insert into public.departments (name)
values ('Engineering'), ('QA'), ('Sales'), ('Marketing'), ('Finance')
on conflict (name) do nothing;

insert into public.job_openings (title, department, positions, location, description, status, created_by, created_at)
select v.title, v.dept, v.pos, v.loc, v.descr, v.status,
       (select id from public.profiles where role = 'hr' order by (id = '9646d613-02f0-464a-bb58-027cb5f9778c') desc limit 1),
       now() - make_interval(days => v.days_ago)
from (values
  ('Frontend Developer', 'Engineering', 2, 'Hyderabad',        'React and TypeScript, 2–5 years.',                 'Open',   30),
  ('Backend Developer',  'Engineering', 1, 'Hyderabad',        'Node.js or Java services, PostgreSQL.',            'Open',   25),
  ('DevOps Engineer',    'Engineering', 1, 'Remote',           'CI/CD, cloud infrastructure, monitoring.',         'Open',   12),
  ('QA Engineer',        'QA',          2, 'Hyderabad',        'Manual and API testing.',                          'Open',   28),
  ('Automation Tester',  'QA',          1, 'Bengaluru',        'Playwright or Selenium test automation.',          'Closed', 40),
  ('Sales Executive',    'Sales',       3, 'Mumbai',           'B2B sales for enterprise accounts.',               'Open',   32),
  ('Account Manager',    'Sales',       1, 'Mumbai',           'Own and grow existing client accounts.',           'Open',   20),
  ('Marketing Analyst',  'Marketing',   1, 'Remote',           'Campaign reporting and market research.',          'Open',   22),
  ('Content Strategist', 'Marketing',   1, 'Hyderabad',        'Website, blog and social content.',                'Closed', 45),
  ('Financial Analyst',  'Finance',     1, 'Hyderabad',        'Budgeting, forecasting and reporting.',            'Open',   36),
  ('Accountant',         'Finance',     1, 'Hyderabad',        'Accounts payable/receivable and month-end close.', 'Open',   15)
) as v(title, dept, pos, loc, descr, status, days_ago)
where not exists (select 1 from public.job_openings j where lower(j.title) = lower(v.title) and j.department = v.dept);

-- ============ Check ============
select status, department, title, positions, location from public.job_openings order by status desc, department, title;

-- Remove the demo roles later:
-- delete from public.job_openings where title in ('Frontend Developer','Backend Developer',
--   'DevOps Engineer','QA Engineer','Automation Tester','Sales Executive','Account Manager','Marketing Analyst',
--   'Content Strategist','Financial Analyst','Accountant');
