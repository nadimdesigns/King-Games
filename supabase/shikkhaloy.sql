-- ShikkhaLoy: table + photo bucket for the Flutter app. Run once in the MASTERZEE Supabase project (SQL editor).
-- WARNING: this prototype has no login, so the policies below let ANY holder of the project's publishable key read, change and delete
-- these rows and photos. Fine for a private test; before real use, add sign-in and replace the policies with per-user ones.

create table if not exists public."ShikkhaLoy" (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  class_name text not null default 'Class 1',
  roll integer not null default 1,
  phone text not null default '',
  guardian text not null default '',
  address text not null default '',
  avatar_url text,
  deleted_at timestamptz,          -- set = the student is in the Recycle Bin
  created_at timestamptz not null default now()
);
create index if not exists shikkhaloy_deleted_idx on public."ShikkhaLoy" (deleted_at);

alter table public."ShikkhaLoy" enable row level security;
drop policy if exists shikkhaloy_all on public."ShikkhaLoy";
create policy shikkhaloy_all on public."ShikkhaLoy" for all to anon, authenticated using (true) with check (true);

-- Public bucket for the avatar photos (15 MB max, images only).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('shikkhaloy-avatars', 'shikkhaloy-avatars', true, 15728640, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists shikkhaloy_avatars_all on storage.objects;
create policy shikkhaloy_avatars_all on storage.objects for all to anon, authenticated
  using (bucket_id = 'shikkhaloy-avatars') with check (bucket_id = 'shikkhaloy-avatars');

-- 40 sample students (only when the table is empty).
insert into public."ShikkhaLoy" (name, class_name, roll, phone, guardian, address)
select
  (array['Rafi','Tanvir','Nusrat','Sadia','Imran','Mim','Arif','Tania','Sakib','Lamia','Fahim','Jannat','Rakib','Mahi','Shuvo','Puspita'])[1 + i % 16] || ' ' ||
  (array['Ahmed','Hossain','Khan','Rahman','Islam','Chowdhury','Akter','Sarker','Mia','Das'])[1 + (i * 7) % 10],
  (array['Play Group','Nursery','Class 1','Class 2','Class 3','Class 4','Class 5','Class 6','Class 7','Class 8','Class 9','Class 10'])[1 + i % 12],
  i / 12 + 1,
  '017' || lpad((10000000 + i * 7919)::text, 8, '0'),
  (array['Rafi','Tanvir','Nusrat','Sadia','Imran','Mim','Arif','Tania'])[1 + (i + 3) % 8] || ' ' || (array['Ahmed','Hossain','Khan','Rahman','Islam'])[1 + i % 5],
  'House ' || (i + 1) || ', Road ' || (i % 9 + 1) || ', Dhaka'
from generate_series(0, 39) as i
where not exists (select 1 from public."ShikkhaLoy");
