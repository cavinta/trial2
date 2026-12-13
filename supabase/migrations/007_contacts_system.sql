create table if not exists public.contacts (
  user_id uuid references public.profiles(id) on delete cascade,
  contact_id uuid references public.profiles(id) on delete cascade,
  created_at timestamptz default now(),
  primary key (user_id, contact_id)
);

-- Indexing for performance
create index if not exists contacts_user_id_idx on public.contacts(user_id);

-- Row Level Security
alter table public.contacts enable row level security;

-- Users can view their own contacts
create policy "Users can view their own contacts"
  on public.contacts for select
  to authenticated
  using (auth.uid() = user_id);

-- Users can add contacts for themselves
create policy "Users can insert their own contacts"
  on public.contacts for insert
  to authenticated
  with check (auth.uid() = user_id);

-- Users can remove their own contacts
create policy "Users can delete their own contacts"
  on public.contacts for delete
  to authenticated
  using (auth.uid() = user_id);

-- Grants
grant select, insert, delete on table public.contacts to authenticated;

-- Helper RPC to check if someone is a contact
create or replace function public.is_contact(target_user_id uuid)
returns boolean
language plpgsql
security definer
as $$
begin
  return exists (
    select 1 from public.contacts
    where user_id = auth.uid()
    and contact_id = target_user_id
  );
end;
$$;

grant execute on function public.is_contact(uuid) to authenticated;
