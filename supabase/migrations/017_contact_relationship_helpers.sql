-- Combined relationship check for efficiency
create or replace function public.get_contact_relationship(target_user_id uuid)
returns json
language plpgsql
security definer
as $$
declare
  v_i_added_them boolean;
  v_they_added_me boolean;
begin
  select exists (
    select 1 from public.contacts where user_id = auth.uid() and contact_id = target_user_id
  ) into v_i_added_them;

  select exists (
    select 1 from public.contacts where user_id = target_user_id and contact_id = auth.uid()
  ) into v_they_added_me;

  return json_build_object(
    'i_added_them', v_i_added_them,
    'they_added_me', v_they_added_me,
    'is_mutual', v_i_added_them and v_they_added_me
  );
end;
$$;

grant execute on function public.get_contact_relationship(uuid) to authenticated;

-- Helper to fetch ONLY mutual contacts
create or replace function public.get_mutual_contacts()
returns setof public.profiles
language plpgsql
security definer
as $$
begin
  return query
  select p.*
  from public.profiles p
  join public.contacts c1 on c1.contact_id = p.id
  join public.contacts c2 on c2.user_id = p.id
  where c1.user_id = auth.uid()
    and c2.contact_id = auth.uid();
end;
$$;

grant execute on function public.get_mutual_contacts() to authenticated;
