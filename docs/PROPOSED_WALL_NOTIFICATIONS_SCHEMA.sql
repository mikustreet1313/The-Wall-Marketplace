-- THE WALL ! — Notifications foundation
-- Phase 1: create a private notification inbox. Client-side writes are intentionally blocked.
begin;

create table if not exists public.wall_notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references auth.users(id) on delete cascade,
  notification_type text not null,
  title text not null,
  body text,
  link text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists wall_notifications_recipient_created_idx
  on public.wall_notifications (recipient_id, created_at desc);

create index if not exists wall_notifications_unread_idx
  on public.wall_notifications (recipient_id, created_at desc)
  where read_at is null;

alter table public.wall_notifications enable row level security;

drop policy if exists "Users can read their own notifications" on public.wall_notifications;
create policy "Users can read their own notifications"
  on public.wall_notifications
  for select
  to authenticated
  using (recipient_id = (select auth.uid()));

revoke all on public.wall_notifications from anon;
revoke all on public.wall_notifications from authenticated;
grant select on public.wall_notifications to authenticated;

commit;
