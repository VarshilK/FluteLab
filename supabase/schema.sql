-- Soundworks Studio database. Run once in the Supabase SQL Editor.
-- Every table uses Row Level Security: each user reads and writes only
-- their own rows and files.

-- Profiles: one per account, made automatically at sign-up.
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  username text unique check (username ~ '^[A-Za-z0-9_.-]{3,30}$'),
  instrument text,
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "Own profile" on public.profiles
  for all to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

create function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, username)
  values (new.id, new.raw_user_meta_data ->> 'username');
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Lets the sign-up form say a username is taken before creating the account.
create function public.username_taken(name text)
returns boolean
language sql
security definer set search_path = ''
stable
as $$
  select exists (
    select 1 from public.profiles where lower(username) = lower(name)
  );
$$;

grant execute on function public.username_taken(text) to anon, authenticated;

-- Coach chats. Messages use the coach server's format:
-- [{role: student | coach, text, attachment?: {title, details}}].
create table public.coach_chats (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  title text not null check (char_length(title) <= 100),
  messages jsonb not null default '[]',
  updated_at timestamptz not null default now()
);

create index coach_chats_by_user on public.coach_chats (user_id, updated_at desc);

alter table public.coach_chats enable row level security;

create policy "Own chats" on public.coach_chats
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Sheet music settings. The PDFs are in the sheet-music bucket below, at
-- <user id>/<piece id>.pdf.
create table public.pieces (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  title text not null check (char_length(title) <= 200),
  storage_path text not null,
  pages int not null check (pages > 0),
  auto_flip boolean not null,
  has_repeats boolean not null,
  beats_per_measure int not null check (beats_per_measure between 1 and 12),
  measures int not null check (measures >= 0),
  bpm int not null check (bpm between 30 and 240),
  last_page int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index pieces_by_user on public.pieces (user_id, created_at);

alter table public.pieces enable row level security;

create policy "Own pieces" on public.pieces
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Some projects do not open new tables to the app automatically. Signed-in
-- users get access here; Row Level Security above still limits them to their
-- own rows. Signed-out visitors get none.
grant select, insert, update, delete on public.profiles, public.coach_chats, public.pieces to authenticated;

-- Private bucket for the PDFs: 20 MB each, PDFs only.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('sheet-music', 'sheet-music', false, 20971520, array['application/pdf']);

create policy "Read own sheet music" on storage.objects
  for select to authenticated
  using (bucket_id = 'sheet-music'
    and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Upload own sheet music" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'sheet-music'
    and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Replace own sheet music" on storage.objects
  for update to authenticated
  using (bucket_id = 'sheet-music'
    and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Delete own sheet music" on storage.objects
  for delete to authenticated
  using (bucket_id = 'sheet-music'
    and (storage.foldername(name))[1] = (select auth.uid())::text);
