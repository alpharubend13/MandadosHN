-- Ejecutar en Supabase SQL Editor.
-- Crea un bucket privado para documentos de identidad y licencias.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('driver-documents','driver-documents',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];

alter table public.worker_applications
 add column if not exists email text,
 add column if not exists identity_path text,
 add column if not exists license_path text;

drop policy if exists "Applicants can upload driver documents" on storage.objects;
create policy "Applicants can upload driver documents"
on storage.objects for insert to anon, authenticated
with check (bucket_id = 'driver-documents');

drop policy if exists "Admins can view driver documents" on storage.objects;
create policy "Admins can view driver documents"
on storage.objects for select to authenticated
using (bucket_id = 'driver-documents' and (select auth.jwt()) -> 'app_metadata' ->> 'role' = 'admin');
