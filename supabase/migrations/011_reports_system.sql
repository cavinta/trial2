create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_id uuid not null, -- Can be post_id or comment_id
  target_type text not null check (target_type in ('post', 'comment')),
  reason text not null,
  status text not null default 'pending' check (status in ('pending', 'reviewed', 'dismissed')),
  created_at timestamptz not null default now()
);

create index if not exists reports_target_id_idx on public.reports(target_id);
create index if not exists reports_reporter_id_idx on public.reports(reporter_id);

-- RLS for Reports
alter table public.reports enable row level security;

-- Reporters can view their own reports
create policy "Users can view their own reports"
  on public.reports for select
  to authenticated
  using (auth.uid() = reporter_id);

-- Authenticated users can create reports
create policy "Authenticated users can create reports"
  on public.reports for insert
  to authenticated
  with check (auth.uid() = reporter_id);

-- Only admins/mods should be able to update/delete reports (not implemented yet, default to none)
-- For now, no update/delete policies for regular users.

grant select, insert on table public.reports to authenticated;
