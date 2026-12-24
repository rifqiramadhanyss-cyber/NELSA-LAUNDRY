create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  role text not null default 'customer' check (role in ('customer','admin','staff')),
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path=public as $$
begin
  insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name',''))
  on conflict(id) do nothing;
  return new;
end; $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create table if not exists public.services (
  id text primary key,
  name text not null,
  description text,
  price_per_kg integer not null check(price_per_kg>=0),
  icon text default '✦',
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);
insert into public.services(id,name,description,price_per_kg,icon,sort_order) values
("cuci-gosok-reguler-3-hari","Cuci Gosok Reguler (3 Hari)","Cuci, gosok, selesai 3 hari",8000,"♧",1),
("cuci-gosok-2-hari","Cuci Gosok (2 Hari)","Cuci dan gosok, selesai 2 hari",8500,"♧",2),
("cuci-gosok-1-hari","Cuci Gosok (1 Hari)","Cuci dan gosok, selesai 1 hari",9000,"♧",3),
("cuci-gosok-express-2-jam","Cuci Gosok Express (2 Jam)","Layanan express 2 jam",10000,"⚡",4),
("cuci-kering-lipat-2-hari","Cuci Kering Lipat (2 Hari)","Cuci kering dan lipat, selesai 2 hari",4500,"◌",5),
("cuci-kering-lipat-1-hari","Cuci Kering Lipat (1 Hari)","Cuci kering dan lipat, selesai 1 hari",5000,"◌",6),
("gosok-3-hari","Gosok (3 Hari)","Layanan gosok, selesai 3 hari",4000,"♨",7),
("gosok-2-hari","Gosok (2 Hari)","Layanan gosok, selesai 2 hari",4500,"♨",8),
("gosok-1-hari","Gosok (1 Hari)","Layanan gosok, selesai 1 hari",5000,"♨",9),
("gosok-express-2-jam","Gosok Express (2 Jam)","Layanan gosok express 2 jam",6000,"⚡",10),
("cuci-basah-1-hari","Cuci Basah (1 Hari)","Cuci basah, selesai 1 hari",4000,"💧",11),
("cuci-basah-2-hari","Cuci Basah (2 Hari)","Cuci basah, selesai 2 hari",3500,"💧",12)
on conflict(id) do update set name=excluded.name, description=excluded.description, price_per_kg=excluded.price_per_kg, icon=excluded.icon, sort_order=excluded.sort_order;

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_code text not null unique default ('NLS-'||to_char(now(),'YYMMDD')||'-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,6))),
  customer_id uuid not null references public.profiles(id),
  service_id text not null references public.services(id),
  weight_kg numeric(7,2) not null check(weight_kg>0),
  total_amount integer not null check(total_amount>=0),
  payment_method text not null check(payment_method in ('cash','qris')),
  payment_status text not null default 'unpaid' check(payment_status in ('unpaid','pending_verification','paid','rejected')),
  status text not null default 'pending' check(status in ('pending','pickup_scheduled','washing','ironing','ready','delivering','completed','cancelled')),
  pickup_at timestamptz not null,
  pickup_address text not null,
  notes text,
  payment_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists orders_customer_idx on public.orders(customer_id,created_at desc);
create index if not exists orders_status_idx on public.orders(status);

create table if not exists public.payment_submissions (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  customer_id uuid not null references public.profiles(id),
  reference text not null,
  note text,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path=public as $$
  select exists(select 1 from public.profiles where id=auth.uid() and role in ('admin','staff'));
$$;

alter table public.profiles enable row level security;
alter table public.services enable row level security;
alter table public.orders enable row level security;
alter table public.payment_submissions enable row level security;

drop policy if exists "profiles read own or admin" on public.profiles;
create policy "profiles read own or admin" on public.profiles for select to authenticated
using (id=auth.uid() or public.is_admin());
drop policy if exists "profiles update own" on public.profiles;
create policy "profiles update own" on public.profiles for update to authenticated
using(id=auth.uid()) with check(id=auth.uid() and role='customer');
drop policy if exists "services public read" on public.services;
create policy "services public read" on public.services for select to anon,authenticated using(is_active or public.is_admin());
drop policy if exists "services admin manage" on public.services;
create policy "services admin manage" on public.services for all to authenticated using(public.is_admin()) with check(public.is_admin());
drop policy if exists "orders customer read own or admin" on public.orders;
create policy "orders customer read own or admin" on public.orders for select to authenticated using(customer_id=auth.uid() or public.is_admin());
drop policy if exists "orders customer create" on public.orders;
create policy "orders customer create" on public.orders for insert to authenticated with check(customer_id=auth.uid() and status='pending' and payment_status='unpaid');
drop policy if exists "orders admin update" on public.orders;
create policy "orders admin update" on public.orders for update to authenticated using(public.is_admin()) with check(public.is_admin());
drop policy if exists "payment submission customer insert" on public.payment_submissions;
create policy "payment submission customer insert" on public.payment_submissions for insert to authenticated with check(customer_id=auth.uid() and exists(select 1 from public.orders o where o.id=order_id and o.customer_id=auth.uid()));
drop policy if exists "payment submission own or admin read" on public.payment_submissions;
create policy "payment submission own or admin read" on public.payment_submissions for select to authenticated using(customer_id=auth.uid() or public.is_admin());

-- Admin bootstrap: after registering the first user, run:
-- update public.profiles set role='admin' where id='AUTH_USER_UUID';


-- Allow admin/staff to inspect QRIS payment references submitted by customers.
drop policy if exists "payment submission admin read" on public.payment_submissions;
create policy "payment submission admin read" on public.payment_submissions for select to authenticated using(public.is_admin());

-- Keep updated_at current on admin changes.
create or replace function public.touch_updated_at() returns trigger language plpgsql as $$
begin new.updated_at=now(); return new; end; $$;
drop trigger if exists orders_touch_updated_at on public.orders;
create trigger orders_touch_updated_at before update on public.orders for each row execute procedure public.touch_updated_at();
