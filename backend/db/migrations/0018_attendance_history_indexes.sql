-- ATT-07: a coach's confirmation history, newest first (also used to count the coach's attitude grants).
create index if not exists ix_attendance_confirmed_by
  on attendances (confirmed_by, confirmed_at desc)
  where confirmed_by is not null;
