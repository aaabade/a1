-- سجل تماريني: إعداد قاعدة البيانات
-- الصق هذا كله في Supabase > SQL Editor ثم اضغط Run. يمكن تشغيله أكثر من مرة دون ضرر.

-- الجلسات: صف لكل جلسة، والتمارين والجولات داخل items
create table if not exists public.sessions (
  user_id    uuid    not null default auth.uid() references auth.users(id) on delete cascade,
  id         text    not null,
  date       date    not null,
  items      jsonb   not null default '[]'::jsonb,
  created    bigint  not null default 0,
  updated    bigint  not null default 0,   -- وقت آخر تعديل من الجهاز (لحل التعارض)
  deleted    boolean not null default false, -- الحذف يُزامن كعلامة حتى يصل لكل الأجهزة
  synced_at  timestamptz not null default now(),
  primary key (user_id, id)
);

-- الملف الشخصي: قائمة التمارين المخصصة، وعلامة إضافة البيانات الأولية مرة واحدة
create table if not exists public.profiles (
  user_id    uuid    primary key default auth.uid() references auth.users(id) on delete cascade,
  ex         jsonb   not null default '{}'::jsonb,
  seeded     boolean not null default false,
  updated    bigint  not null default 0,
  synced_at  timestamptz not null default now()
);

create index if not exists sessions_user_synced on public.sessions (user_id, synced_at);

-- يُحدّث وقت المزامنة على الخادم مع كل كتابة
create or replace function public.sijil_touch() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.synced_at := clock_timestamp();
  return new;
end $$;

drop trigger if exists sessions_touch on public.sessions;
create trigger sessions_touch before insert or update on public.sessions
  for each row execute function public.sijil_touch();
drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before insert or update on public.profiles
  for each row execute function public.sijil_touch();

-- حماية البيانات: كل مستخدم يرى ويعدّل بياناته فقط
alter table public.sessions enable row level security;
alter table public.profiles enable row level security;

drop policy if exists "own sessions" on public.sessions;
create policy "own sessions" on public.sessions for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

drop policy if exists "own profile" on public.profiles;
create policy "own profile" on public.profiles for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

revoke all on public.sessions, public.profiles from anon;
grant select, insert, update, delete on public.sessions, public.profiles to authenticated;

-- إبقاء المشروع نشطًا: دالة بسيطة يستدعيها GitHub كل 3 أيام (لا تقرأ أي بيانات)
create or replace function public.keepalive() returns integer
language sql stable set search_path = '' as $$ select 1 $$;
grant execute on function public.keepalive() to anon, authenticated;
