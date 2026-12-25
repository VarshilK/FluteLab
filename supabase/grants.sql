-- Lets signed-in users reach their own rows through the app. Row Level Security
-- still limits each user to their own data. Already part of schema.sql; run this
-- once on a project set up before it was added.

grant select, insert, update, delete on public.profiles, public.coach_chats, public.pieces to authenticated;
