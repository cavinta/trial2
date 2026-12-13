-- Allow users to see who has added them as a contact
create policy "Users can see who added them"
  on public.contacts for select
  to authenticated
  using (auth.uid() = contact_id);

-- Helper RPC to check if someone has added me
create or replace function public.is_added_by(requester_id uuid)
returns boolean
language plpgsql
security definer
as $$
begin
  return exists (
    select 1 from public.contacts
    where user_id = requester_id
    and contact_id = auth.uid()
  );
end;
$$;

grant execute on function public.is_added_by(uuid) to authenticated;

-- Helper to fetch all users who added me but I haven't added back
create or replace function public.get_incoming_contact_requests()
returns setof public.profiles
language plpgsql
security definer
as $$
begin
  return query
  select p.*
  from public.profiles p
  join public.contacts c on c.user_id = p.id
  where c.contact_id = auth.uid()
  and not exists (
    select 1 from public.contacts
    where user_id = auth.uid()
    and contact_id = p.id
  );
end;
$$;

grant execute on function public.get_incoming_contact_requests() to authenticated;
