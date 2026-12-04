-- Hiring Prospects Tracker — live dashboard updates (Supabase Realtime)
-- Run in Supabase: SQL Editor > New query > paste ALL of this > Run
-- Safe to run again. Without it the dashboard still works and refreshes every 30 seconds.
--
-- Realtime still respects Row Level Security: department members only get
-- changes for their own department, and only HR gets open-role changes.

do $$
declare t text;
begin
  foreach t in array array['prospects', 'status_history', 'job_openings', 'departments'] loop
    if exists (select 1 from pg_tables where schemaname = 'public' and tablename = t)
       and not exists (select 1 from pg_publication_tables
                       where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- Check: these tables should be listed
select tablename from pg_publication_tables
where pubname = 'supabase_realtime' and schemaname = 'public'
order by tablename;
