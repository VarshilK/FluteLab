-- Daily question limits for the coach. Run once in the SQL Editor, after schema.sql.
-- Only the coach function (with the service role) can touch this table.

create table public.coach_usage (
  day date not null,
  who text not null,
  count int not null default 0,
  primary key (day, who)
);

alter table public.coach_usage enable row level security;

-- Counts one question for `who` (a user id or device id). Returns the questions
-- left today after this one, -1 when `who` has used theirs, or -2 when the
-- daily pool for everyone is used up.
create function public.coach_take(who text, per_who int, per_day int)
returns int
language plpgsql
security definer set search_path = ''
as $$
declare
  today date := (now() at time zone 'utc')::date;
  total int;
  used int;
begin
  perform pg_advisory_xact_lock(hashtext('coach' || today::text));
  select coalesce(sum(u.count), 0) into total from public.coach_usage u where u.day = today;
  if total >= per_day then
    return -2;
  end if;
  insert into public.coach_usage as u (day, who, count)
  values (today, coach_take.who, 1)
  on conflict (day, who) do update set count = u.count + 1
    where u.count < per_who
  returning u.count into used;
  if used is null then
    return -1;
  end if;
  return least(per_who - used, per_day - total - 1);
end;
$$;

-- Gives a question back when the coach could not answer it.
create function public.coach_refund(who text)
returns void
language sql
security definer set search_path = ''
as $$
  update public.coach_usage set count = greatest(count - 1, 0)
  where day = (now() at time zone 'utc')::date and coach_usage.who = coach_refund.who;
$$;

revoke execute on function public.coach_take(text, int, int) from public, anon, authenticated;
revoke execute on function public.coach_refund(text) from public, anon, authenticated;
grant execute on function public.coach_take(text, int, int) to service_role;
grant execute on function public.coach_refund(text) to service_role;
