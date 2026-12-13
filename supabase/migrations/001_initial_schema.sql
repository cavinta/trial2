create extension if not exists pgcrypto;

-- 1
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null,
  first_name text not null,
  last_name text not null,
  email text not null,
  mobile_number text not null,
  date_of_birth date not null,
  gender text not null,
  login_count integer not null default 0,
  face_verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists profiles_username_lower_uidx
  on public.profiles (lower(username));

create unique index if not exists profiles_email_lower_uidx
  on public.profiles (lower(email));

create unique index if not exists profiles_mobile_number_uidx
  on public.profiles (mobile_number);

-- 2
create table if not exists public.user_roles (
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null check (role in ('aspirant', 'cyclist', 'fitter')),
  created_at timestamptz not null default now(),
  primary key (user_id, role)
);

create or replace function public.enforce_user_role_exclusivity()
returns trigger
language plpgsql
as $$
begin
  if new.role = 'aspirant' then
    if exists (
      select 1 from public.user_roles
      where user_id = new.user_id and role <> 'aspirant'
    ) then
      raise exception 'Aspirant accounts cannot be combined with Cyclist or Bicycle Fitter roles.';
    end if;
  else
    if exists (
      select 1 from public.user_roles
      where user_id = new.user_id and role = 'aspirant'
    ) then
      raise exception 'Aspirant accounts cannot be combined with Cyclist or Bicycle Fitter roles.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_enforce_user_role_exclusivity on public.user_roles;
create trigger trg_enforce_user_role_exclusivity
  before insert or update on public.user_roles
  for each row
  execute function public.enforce_user_role_exclusivity();

-- 3
create table if not exists public.aspirant_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.cyclist_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.bicycle_fitter_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  professional_display_name text,
  shop_or_business_name text,
  business_address text,
  years_of_experience text,
  specialization text,
  professional_submitted boolean not null default false,
  verification_status text not null default 'pending'
    check (verification_status in ('pending', 'verified', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 4
create table if not exists public.professional_documents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  doc_kind text not null check (doc_kind in ('certification', 'supporting')),
  file_name text not null,
  storage_path text not null,
  mime_type text,
  size_bytes bigint,
  extension text,
  created_at timestamptz not null default now()
);

create index if not exists professional_documents_user_id_idx
  on public.professional_documents (user_id);

-- 5
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row
  execute function public.set_updated_at();

drop trigger if exists trg_fitter_profiles_updated_at on public.bicycle_fitter_profiles;
create trigger trg_fitter_profiles_updated_at
  before update on public.bicycle_fitter_profiles
  for each row
  execute function public.set_updated_at();

-- 6
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_username text;
  v_first_name text;
  v_last_name text;
  v_mobile text;
  v_dob date;
  v_gender text;
  v_roles jsonb;
  v_role text;
  v_has_aspirant boolean := false;
  v_has_cyclist boolean := false;
  v_has_fitter boolean := false;
begin
  -- Extract metadata with defaults
  v_username := regexp_replace(trim(coalesce(v_meta->>'username', '')), '^@', '');
  if v_username = '' then
    v_username := split_part(coalesce(new.email, new.id::text), '@', 1);
  end if;

  v_first_name := trim(coalesce(v_meta->>'first_name', 'User'));
  v_last_name := trim(coalesce(v_meta->>'last_name', ''));
  v_mobile := trim(coalesce(v_meta->>'mobile_number', ''));

  -- Safer date casting
  begin
    v_dob := (v_meta->>'date_of_birth')::date;
  exception when others then
    v_dob := '1900-01-01'::date;
  end;

  v_gender := trim(coalesce(v_meta->>'gender', 'Prefer not to say'));

  -- Ensure username uniqueness
  if exists (select 1 from public.profiles where lower(username) = lower(v_username)) then
    v_username := v_username || '_' || substr(new.id::text, 1, 4);
  end if;

  -- Insert into public.profiles
  -- We use ON CONFLICT (id) DO UPDATE to ensure that if a record somehow exists, we update it
  insert into public.profiles (
    id, username, first_name, last_name, email, mobile_number, date_of_birth, gender
  ) values (
    new.id,
    v_username,
    v_first_name,
    v_last_name,
    lower(trim(coalesce(new.email, ''))),
    v_mobile,
    v_dob,
    v_gender
  )
  on conflict (id) do update set
    username = excluded.username,
    first_name = excluded.first_name,
    last_name = excluded.last_name,
    email = excluded.email,
    updated_at = now();

  -- Extract roles from metadata array
  v_roles := v_meta->'roles';
  if v_roles is not null and jsonb_typeof(v_roles) = 'array' then
    v_has_aspirant := v_roles @> '["aspirant"]'::jsonb;
    v_has_cyclist := v_roles @> '["cyclist"]'::jsonb;
    v_has_fitter := v_roles @> '["fitter"]'::jsonb;
  end if;

  -- Default to cyclist if no roles provided
  if not (v_has_aspirant or v_has_cyclist or v_has_fitter) then
    v_has_cyclist := true;
  end if;

  -- Atomic insertion of roles and sub-profiles
  if v_has_aspirant then
    insert into public.user_roles (user_id, role) values (new.id, 'aspirant') on conflict do nothing;
    insert into public.aspirant_profiles (user_id) values (new.id) on conflict do nothing;
  else
    if v_has_cyclist then
      insert into public.user_roles (user_id, role) values (new.id, 'cyclist') on conflict do nothing;
      insert into public.cyclist_profiles (user_id) values (new.id) on conflict do nothing;
    end if;
    if v_has_fitter then
      insert into public.user_roles (user_id, role) values (new.id, 'fitter') on conflict do nothing;
      insert into public.bicycle_fitter_profiles (user_id) values (new.id) on conflict do nothing;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- 7
create or replace function public.check_registration_availability(
  p_username text,
  p_email text,
  p_mobile text
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_username text := lower(regexp_replace(trim(coalesce(p_username, '')), '^@', ''));
  v_email text := lower(trim(coalesce(p_email, '')));
  v_mobile text := trim(coalesce(p_mobile, ''));
  v_username_taken boolean := false;
  v_email_taken boolean := false;
  v_mobile_taken boolean := false;
begin
  if v_username <> '' then
    select exists(
      select 1 from public.profiles where lower(username) = v_username
    ) into v_username_taken;
  end if;

  if v_email <> '' then
    select (
      exists(select 1 from public.profiles where lower(email) = v_email)
      or exists(select 1 from auth.users where lower(email) = v_email)
    ) into v_email_taken;
  end if;

  if v_mobile <> '' then
    select exists(
      select 1 from public.profiles where mobile_number = v_mobile
    ) into v_mobile_taken;
  end if;

  return jsonb_build_object(
    'username_taken', v_username_taken,
    'email_taken', v_email_taken,
    'mobile_taken', v_mobile_taken
  );
end;
$$;

grant execute on function public.check_registration_availability(text, text, text)
  to anon, authenticated;

create or replace function public.increment_login_count()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  update public.profiles
  set login_count = login_count + 1,
      updated_at = now()
  where id = auth.uid()
  returning login_count into v_count;

  return coalesce(v_count, 0);
end;
$$;

grant execute on function public.increment_login_count() to authenticated;

create or replace function public.upgrade_user_roles(p_roles text[])
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_has_aspirant boolean := false;
  v_has_cyclist boolean := false;
  v_has_fitter boolean := false;
  v_role text;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;
  if p_roles is null or array_length(p_roles, 1) is null then
    raise exception 'At least one account role must be selected.';
  end if;

  foreach v_role in array p_roles loop
    if v_role = 'aspirant' then
      v_has_aspirant := true;
    elsif v_role = 'cyclist' then
      v_has_cyclist := true;
    elsif v_role = 'fitter' then
      v_has_fitter := true;
    else
      raise exception 'Invalid role: %', v_role;
    end if;
  end loop;

  if v_has_aspirant and (v_has_cyclist or v_has_fitter) then
    raise exception 'Aspirant accounts cannot be combined with Cyclist or Bicycle Fitter roles.';
  end if;

  delete from public.user_roles where user_id = v_uid;

  if v_has_aspirant then
    insert into public.user_roles (user_id, role) values (v_uid, 'aspirant');
    insert into public.aspirant_profiles (user_id) values (v_uid) on conflict do nothing;
    delete from public.cyclist_profiles where user_id = v_uid;
    delete from public.bicycle_fitter_profiles where user_id = v_uid;
  else
    delete from public.aspirant_profiles where user_id = v_uid;
    if v_has_cyclist then
      insert into public.user_roles (user_id, role) values (v_uid, 'cyclist');
      insert into public.cyclist_profiles (user_id) values (v_uid) on conflict do nothing;
    else
      delete from public.cyclist_profiles where user_id = v_uid;
    end if;
    if v_has_fitter then
      insert into public.user_roles (user_id, role) values (v_uid, 'fitter');
      insert into public.bicycle_fitter_profiles (user_id) values (v_uid) on conflict do nothing;
    else
      delete from public.bicycle_fitter_profiles where user_id = v_uid;
    end if;
  end if;
end;
$$;

grant execute on function public.upgrade_user_roles(text[]) to authenticated;

-- 8
alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.aspirant_profiles enable row level security;
alter table public.cyclist_profiles enable row level security;
alter table public.bicycle_fitter_profiles enable row level security;
alter table public.professional_documents enable row level security;

-- profiles
drop policy if exists "Users can view own profile" on public.profiles;
create policy "Anyone can view profiles"
  on public.profiles for select
  to authenticated
  using (true);

drop policy if exists "Users can update own profile" on public.profiles;
create policy "Users can update own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- user_roles
drop policy if exists "Users can view own roles" on public.user_roles;
create policy "Users can view own roles"
  on public.user_roles for select
  to authenticated
  using (auth.uid() = user_id);

-- aspirant_profiles
drop policy if exists "Users can view own aspirant profile" on public.aspirant_profiles;
create policy "Users can view own aspirant profile"
  on public.aspirant_profiles for select
  to authenticated
  using (auth.uid() = user_id);

-- cyclist_profiles
drop policy if exists "Users can view own cyclist profile" on public.cyclist_profiles;
create policy "Users can view own cyclist profile"
  on public.cyclist_profiles for select
  to authenticated
  using (auth.uid() = user_id);

-- bicycle_fitter_profiles
drop policy if exists "Users can view own fitter profile" on public.bicycle_fitter_profiles;
create policy "Users can view own fitter profile"
  on public.bicycle_fitter_profiles for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Fitters can insert own fitter profile" on public.bicycle_fitter_profiles;
create policy "Fitters can insert own fitter profile"
  on public.bicycle_fitter_profiles for insert
  to authenticated
  with check (
    auth.uid() = user_id
    and exists (
      select 1 from public.user_roles
      where user_id = auth.uid() and role = 'fitter'
    )
  );

drop policy if exists "Fitters can update own fitter profile" on public.bicycle_fitter_profiles;
create policy "Fitters can update own fitter profile"
  on public.bicycle_fitter_profiles for update
  to authenticated
  using (auth.uid() = user_id)
  with check (
    auth.uid() = user_id
    and exists (
      select 1 from public.user_roles
      where user_id = auth.uid() and role = 'fitter'
    )
  );

-- professional_documents
drop policy if exists "Fitters can view own documents" on public.professional_documents;
create policy "Fitters can view own documents"
  on public.professional_documents for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Fitters can insert own documents" on public.professional_documents;
create policy "Fitters can insert own documents"
  on public.professional_documents for insert
  to authenticated
  with check (
    auth.uid() = user_id
    and exists (
      select 1 from public.user_roles
      where user_id = auth.uid() and role = 'fitter'
    )
  );

drop policy if exists "Fitters can delete own documents" on public.professional_documents;
create policy "Fitters can delete own documents"
  on public.professional_documents for delete
  to authenticated
  using (auth.uid() = user_id);

-- 8b
grant usage on schema public to anon, authenticated;

grant select, update on table public.profiles to authenticated;
grant select on table public.user_roles to authenticated;
grant select on table public.aspirant_profiles to authenticated;
grant select on table public.cyclist_profiles to authenticated;
grant select, insert, update on table public.bicycle_fitter_profiles to authenticated;
grant select, insert, delete on table public.professional_documents to authenticated;

-- 9
insert into storage.buckets (id, name, public, file_size_limit)
values ('fitter-documents', 'fitter-documents', false, 10485760)
on conflict (id) do nothing;

drop policy if exists "Fitters can upload own documents" on storage.objects;
create policy "Fitters can upload own documents"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'fitter-documents'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Fitters can view own stored documents" on storage.objects;
create policy "Fitters can view own stored documents"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'fitter-documents'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Fitters can delete own stored documents" on storage.objects;
create policy "Fitters can delete own stored documents"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'fitter-documents'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
