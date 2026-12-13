grant usage on schema public to anon, authenticated;

grant select, update on table public.profiles to authenticated;
grant select on table public.user_roles to authenticated;
grant select on table public.aspirant_profiles to authenticated;
grant select on table public.cyclist_profiles to authenticated;
grant select, insert, update on table public.bicycle_fitter_profiles to authenticated;
grant select, insert, delete on table public.professional_documents to authenticated;
