-- App-level user record, one row per Supabase Auth user.
create table public.users (
  id         uuid primary key references auth.users (id) on delete cascade,
  email      text unique,
  created_at timestamptz not null default now()
);

-- Each user can only see and edit their own row.
alter table public.users enable row level security;

create policy "Users can read their own row"
  on public.users for select
  to authenticated
  using ((select auth.uid()) = id);

create policy "Users can update their own row"
  on public.users for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);
