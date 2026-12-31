-- شغّل هذا الملف كاملاً في Supabase: SQL Editor > New query > Run
create extension if not exists pgcrypto;

create table zones (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  price_per_liter numeric not null default 0,
  service_fee numeric not null default 0,
  created_at timestamptz default now()
);

create table employees (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  email text unique,
  job_title text,
  permission text not null default 'read' check (permission in ('admin','write','read')),
  active boolean not null default true,
  created_at timestamptz default now()
);

create table zone_commissions (
  id uuid primary key default gen_random_uuid(),
  zone_id uuid not null references zones(id) on delete cascade,
  employee_id uuid not null references employees(id) on delete cascade,
  job_title text,
  type text not null check (type in ('percent','fixed','per_liter')),
  value numeric not null default 0
);

create table customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  address text,
  meter_no text,
  zone_id uuid references zones(id),
  last_reading numeric not null default 0,
  created_at timestamptz default now()
);

create table readings (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references customers(id),
  previous_reading numeric not null default 0,
  reading numeric not null,
  liters numeric not null default 0,
  created_by uuid references employees(id),
  created_at timestamptz default now()
);

create table invoices (
  id uuid primary key default gen_random_uuid(),
  number bigint generated always as identity,
  customer_id uuid not null references customers(id),
  zone_id uuid references zones(id),
  reading_id uuid references readings(id),
  liters numeric not null default 0,
  price_per_liter numeric not null default 0,
  service_fee numeric not null default 0,
  amount numeric not null default 0,
  created_by uuid references employees(id),
  created_at timestamptz default now()
);

create table invoice_commissions (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references invoices(id) on delete cascade,
  employee_id uuid not null references employees(id),
  job_title text,
  type text,
  value numeric,
  amount numeric not null default 0,
  created_at timestamptz default now()
);

create table payments (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid references invoices(id) on delete set null,
  customer_id uuid not null references customers(id),
  amount numeric not null,
  note text,
  created_by uuid references employees(id),
  created_at timestamptz default now()
);

create table employee_payouts (
  id uuid primary key default gen_random_uuid(),
  employee_id uuid not null references employees(id),
  amount numeric not null,
  note text,
  created_by uuid references employees(id),
  created_at timestamptz default now()
);

create table notifications (
  id uuid primary key default gen_random_uuid(),
  employee_id uuid not null references employees(id) on delete cascade,
  title text,
  body text,
  read boolean not null default false,
  created_at timestamptz default now()
);

-- صلاحية المستخدم الحالي حسب بريده
create or replace function public.my_perm() returns text
language sql stable security definer set search_path = public as $$
  select permission from employees
  where active and lower(email) = lower(coalesce(auth.jwt()->>'email',''))
  limit 1
$$;

do $$
declare t text;
begin
  foreach t in array array['zones','employees','zone_commissions','customers','readings','invoices',
                           'invoice_commissions','payments','employee_payouts','notifications'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy "read_%s" on %I for select to authenticated using (public.my_perm() is not null)', t, t);
  end loop;

  -- للمدير فقط
  foreach t in array array['zones','employees','zone_commissions','employee_payouts'] loop
    execute format('create policy "admin_%s" on %I for all to authenticated using (public.my_perm() = ''admin'') with check (public.my_perm() = ''admin'')', t, t);
  end loop;

  -- للمدير والمسجّلين
  foreach t in array array['customers','readings','invoices','invoice_commissions','payments','notifications'] loop
    execute format('create policy "ins_%s" on %I for insert to authenticated with check (public.my_perm() in (''admin'',''write''))', t, t);
    execute format('create policy "upd_%s" on %I for update to authenticated using (public.my_perm() in (''admin'',''write'')) with check (public.my_perm() in (''admin'',''write''))', t, t);
    execute format('create policy "del_%s" on %I for delete to authenticated using (public.my_perm() = ''admin'')', t, t);
  end loop;
end $$;

-- أي موظف يستطيع تعليم إشعاراته كمقروءة
create policy "notif_mark_read" on notifications for update to authenticated
  using (public.my_perm() is not null) with check (public.my_perm() is not null);

-- الإشعارات الفورية داخل التطبيق
alter publication supabase_realtime add table notifications;

-- أول مدير: اسم المستخدم admin. أنشئ له مستخدماً في Authentication > Users بالبريد admin@saqyak.app وكلمة مرور تختارها
insert into employees (name, email, permission, job_title)
values ('المدير', 'admin@saqyak.app', 'admin', 'مدير النظام');
