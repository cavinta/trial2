insert into storage.buckets (id, name, public, file_size_limit)
values ('chat-attachments', 'chat-attachments', true, 5242880) -- 5MB limit, public for simplicity in viewing
on conflict (id) do nothing;

-- Allow users to upload to their own folder within chat-attachments
create policy "Users can upload chat attachments"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'chat-attachments'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Allow participants to view attachments (currently public bucket, but policies can be stricter)
create policy "Anyone can view chat attachments"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'chat-attachments'
  );

-- Allow users to delete their own attachments
create policy "Users can delete their own chat attachments"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'chat-attachments'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
