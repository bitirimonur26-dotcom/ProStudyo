-- ProStüdyo Ortak Profil Tablosu (iPhone 5s · iPhone 16 · Android 8+ · Windows 11)
-- Supabase Dashboard -> SQL Editor bölümüne yapıştırıp Run'a bas.

create table if not exists public.prostudyo_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  profile_json jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.prostudyo_profiles enable row level security;

create policy "Kullanici kendi profilini gorebilir"
  on public.prostudyo_profiles for select
  using (auth.uid() = user_id);

create policy "Kullanici kendi profilini kaydedebilir"
  on public.prostudyo_profiles for insert
  with check (auth.uid() = user_id);

create policy "Kullanici kendi profilini guncelleyebilir"
  on public.prostudyo_profiles for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
