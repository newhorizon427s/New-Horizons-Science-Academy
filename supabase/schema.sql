-- New Horizons Science Academy: initial relational schema
-- Review and test in a non-production Supabase project before launch.
create extension if not exists pgcrypto;

create type public.app_role as enum ('admin','teacher','student','parent');
create type public.learning_mode as enum ('on_campus','online','home_tuition');
create type public.enrollment_status as enum ('pending','active','rejected','withdrawn');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  phone text,
  email text,
  role public.app_role not null default 'student',
  created_at timestamptz not null default now()
);

create table public.students (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid unique references public.profiles(id) on delete set null,
  student_code text unique,
  full_name text not null,
  b_form_number text not null,
  date_of_birth date,
  guardian_name text not null,
  guardian_phone text not null,
  guardian_email text,
  previous_institute text,
  previous_qualification text,
  programme text not null,
  course_name text,
  learning_mode public.learning_mode not null,
  preferred_timing text,
  special_requirements text,
  referral_source text,
  status public.enrollment_status not null default 'pending',
  created_at timestamptz not null default now(),
  constraint b_form_not_blank check (length(trim(b_form_number)) > 0)
);

create table public.parent_student_links (
  parent_profile_id uuid not null references public.profiles(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  approved_by uuid references public.profiles(id),
  approved_at timestamptz,
  primary key(parent_profile_id, student_id)
);

create table public.courses (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  programme text not null,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.batches (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id),
  name text not null,
  teacher_profile_id uuid references public.profiles(id),
  learning_mode public.learning_mode not null,
  start_date date,
  is_active boolean not null default true
);

create table public.enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  batch_id uuid not null references public.batches(id) on delete cascade,
  status public.enrollment_status not null default 'pending',
  enrolled_at timestamptz not null default now(),
  unique(student_id, batch_id)
);

create table public.class_sessions (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.batches(id) on delete cascade,
  title text not null,
  starts_at timestamptz not null,
  ends_at timestamptz,
  meet_url text,
  created_by uuid references public.profiles(id),
  is_published boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.attendance (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  batch_id uuid not null references public.batches(id) on delete cascade,
  session_date date not null,
  status text not null check (status in ('present','absent','late','leave')),
  marked_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  unique(student_id, batch_id, session_date)
);

create table public.fee_invoices (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  invoice_number text unique not null,
  amount_due numeric(12,2) not null check (amount_due >= 0),
  due_date date,
  status text not null check (status in ('unpaid','partially_paid','paid','waived')) default 'unpaid',
  created_at timestamptz not null default now()
);

create table public.fee_payments (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.fee_invoices(id) on delete cascade,
  amount_paid numeric(12,2) not null check (amount_paid > 0),
  payment_method text,
  reference_number text,
  received_by uuid references public.profiles(id),
  paid_at timestamptz not null default now()
);

create table public.assessments (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.batches(id) on delete cascade,
  title text not null,
  category text not null check (category in ('weekly','monthly','revision_test_session','topic_wise','chapter_wise','half_book','full_book')),
  total_marks numeric(8,2) not null check (total_marks > 0),
  assessment_date date,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.assessment_results (
  id uuid primary key default gen_random_uuid(),
  assessment_id uuid not null references public.assessments(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  marks_obtained numeric(8,2) not null check (marks_obtained >= 0),
  remarks text,
  entered_by uuid references public.profiles(id),
  unique(assessment_id, student_id)
);

create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  audience text not null default 'all',
  published_at timestamptz,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- Enable RLS. Policies below are intentionally conservative starter policies.
alter table public.profiles enable row level security;
alter table public.students enable row level security;
alter table public.parent_student_links enable row level security;
alter table public.courses enable row level security;
alter table public.batches enable row level security;
alter table public.enrollments enable row level security;
alter table public.class_sessions enable row level security;
alter table public.attendance enable row level security;
alter table public.fee_invoices enable row level security;
alter table public.fee_payments enable row level security;
alter table public.assessments enable row level security;
alter table public.assessment_results enable row level security;
alter table public.announcements enable row level security;

-- Helper: role is read from the protected profiles table.
create or replace function public.current_app_role()
returns public.app_role language sql stable security definer
set search_path = public
as $$
  select role from public.profiles where id = auth.uid()
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer
set search_path = public
as $$
  select coalesce(public.current_app_role() = 'admin', false)
$$;

-- Profiles: users can read/update their own basic profile; admins can manage all.
create policy "profile self read" on public.profiles for select to authenticated
using (id = auth.uid() or public.is_admin());
create policy "profile self update" on public.profiles for update to authenticated
using (id = auth.uid() and role = (select role from public.profiles p where p.id = auth.uid()))
with check (id = auth.uid());
create policy "admin manage profiles" on public.profiles for all to authenticated
using (public.is_admin()) with check (public.is_admin());

-- Students: admin full access; students read their own record; linked parents read their child.
create policy "admin manage students" on public.students for all to authenticated
using (public.is_admin()) with check (public.is_admin());
create policy "student read own record" on public.students for select to authenticated
using (profile_id = auth.uid());
create policy "parent read linked students" on public.students for select to authenticated
using (exists(select 1 from public.parent_student_links l where l.student_id = id and l.parent_profile_id = auth.uid() and l.approved_at is not null));

create policy "admin manage parent links" on public.parent_student_links for all to authenticated
using (public.is_admin()) with check (public.is_admin());
create policy "parent read own links" on public.parent_student_links for select to authenticated
using (parent_profile_id = auth.uid());

-- Academic catalogue: signed-in users may view active courses/batches.
create policy "read active courses" on public.courses for select to authenticated using (is_active or public.is_admin());
create policy "admin manage courses" on public.courses for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "read active batches" on public.batches for select to authenticated using (is_active or public.is_admin());
create policy "admin manage batches" on public.batches for all to authenticated using (public.is_admin()) with check (public.is_admin());

create policy "admin manage enrollments" on public.enrollments for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "student read own enrollments" on public.enrollments for select to authenticated
using (exists(select 1 from public.students s where s.id = student_id and s.profile_id = auth.uid()));
create policy "parent read linked enrollments" on public.enrollments for select to authenticated
using (exists(select 1 from public.parent_student_links l where l.student_id = student_id and l.parent_profile_id = auth.uid() and l.approved_at is not null));

create policy "admin manage sessions" on public.class_sessions for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "teacher manage own batch sessions" on public.class_sessions for all to authenticated
using (exists(select 1 from public.batches b where b.id = batch_id and b.teacher_profile_id = auth.uid()))
with check (exists(select 1 from public.batches b where b.id = batch_id and b.teacher_profile_id = auth.uid()));
create policy "enrolled students read published sessions" on public.class_sessions for select to authenticated
using (is_published and exists(select 1 from public.enrollments e join public.students s on s.id=e.student_id where e.batch_id=class_sessions.batch_id and e.status='active' and s.profile_id=auth.uid()));

create policy "admin manage attendance" on public.attendance for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "teacher manage batch attendance" on public.attendance for all to authenticated
using (exists(select 1 from public.batches b where b.id=batch_id and b.teacher_profile_id=auth.uid()))
with check (exists(select 1 from public.batches b where b.id=batch_id and b.teacher_profile_id=auth.uid()));
create policy "student read own attendance" on public.attendance for select to authenticated
using (exists(select 1 from public.students s where s.id=student_id and s.profile_id=auth.uid()));
create policy "parent read linked attendance" on public.attendance for select to authenticated
using (exists(select 1 from public.parent_student_links l where l.student_id=attendance.student_id and l.parent_profile_id=auth.uid() and l.approved_at is not null));

create policy "admin manage invoices" on public.fee_invoices for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "student read own invoices" on public.fee_invoices for select to authenticated
using (exists(select 1 from public.students s where s.id=student_id and s.profile_id=auth.uid()));
create policy "parent read linked invoices" on public.fee_invoices for select to authenticated
using (exists(select 1 from public.parent_student_links l where l.student_id=fee_invoices.student_id and l.parent_profile_id=auth.uid() and l.approved_at is not null));
create policy "admin manage payments" on public.fee_payments for all to authenticated
using (public.is_admin()) with check (public.is_admin());
create policy "admin manage assessments" on public.assessments for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "teacher manage own assessments" on public.assessments for all to authenticated
using (exists(select 1 from public.batches b where b.id=batch_id and b.teacher_profile_id=auth.uid()))
with check (exists(select 1 from public.batches b where b.id=batch_id and b.teacher_profile_id=auth.uid()));
create policy "students read own results" on public.assessment_results for select to authenticated
using (exists(select 1 from public.students s where s.id=student_id and s.profile_id=auth.uid()));
create policy "parents read linked results" on public.assessment_results for select to authenticated
using (exists(select 1 from public.parent_student_links l where l.student_id=assessment_results.student_id and l.parent_profile_id=auth.uid() and l.approved_at is not null));
create policy "admin manage results" on public.assessment_results for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "teacher manage results" on public.assessment_results for all to authenticated
using (exists(select 1 from public.assessments a join public.batches b on b.id=a.batch_id where a.id=assessment_id and b.teacher_profile_id=auth.uid()))
with check (exists(select 1 from public.assessments a join public.batches b on b.id=a.batch_id where a.id=assessment_id and b.teacher_profile_id=auth.uid()));

create policy "read relevant announcements" on public.announcements for select to authenticated
using (published_at is not null and (audience='all' or audience=public.current_app_role()::text));
create policy "admin manage announcements" on public.announcements for all to authenticated using (public.is_admin()) with check (public.is_admin());
