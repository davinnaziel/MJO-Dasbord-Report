-- MJO Dashboard Report: tabel dan aturan akses. Jalankan sekali di SQL Editor.

create table public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
create table public.brands (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  created_at timestamptz not null default now()
);
create table public.brand_members (
  user_id uuid not null references auth.users(id) on delete cascade,
  brand_id uuid not null references public.brands(id) on delete cascade,
  primary key (user_id, brand_id)
);
-- data: hanya yang boleh dilihat klien
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid not null references public.brands(id) on delete cascade,
  file_name text not null,
  period_from date not null,
  period_to date not null,
  status text not null default 'draft' check (status in ('draft','published')),
  data jsonb not null,
  uploaded_at timestamptz not null default now(),
  unique (brand_id, file_name)
);
-- khusus tim MJO: reachout, scoring, follow-up, catatan
create table public.report_internal (
  report_id uuid primary key references public.reports(id) on delete cascade,
  data jsonb not null
);

create function public.is_admin() returns boolean
language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.admins where user_id = auth.uid()) $$;

alter table public.admins enable row level security;
alter table public.brands enable row level security;
alter table public.brand_members enable row level security;
alter table public.reports enable row level security;
alter table public.report_internal enable row level security;

revoke all on public.admins, public.brands, public.brand_members, public.reports, public.report_internal from anon, authenticated;
grant select on public.admins to authenticated;
grant select, insert, update, delete on public.brands, public.brand_members, public.reports, public.report_internal to authenticated;

create policy "lihat status admin sendiri" on public.admins for select to authenticated
  using (user_id = auth.uid());

create policy "admin kelola brand" on public.brands for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
create policy "klien lihat brandnya" on public.brands for select to authenticated
  using (exists (select 1 from public.brand_members m where m.brand_id = brands.id and m.user_id = auth.uid()));

create policy "admin kelola anggota" on public.brand_members for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
create policy "lihat keanggotaan sendiri" on public.brand_members for select to authenticated
  using (user_id = auth.uid());

create policy "admin kelola report" on public.reports for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
create policy "klien lihat report terbit" on public.reports for select to authenticated
  using (status = 'published' and exists (
    select 1 from public.brand_members m where m.brand_id = reports.brand_id and m.user_id = auth.uid()));

create policy "hanya admin" on public.report_internal for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
