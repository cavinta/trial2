-- Allow users to update their own contact records (required for upsert)
create policy "Users can update their own contacts"
  on public.contacts for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Grant update privilege
grant update on table public.contacts to authenticated;
