-- Meta Business - Supabase setup
-- نفّذ هذا الملف بالكامل في SQL Editor داخل مشروع Supabase.

create extension if not exists pgcrypto;

create table if not exists public.app_settings (
  id uuid primary key default gen_random_uuid(),
  app_name text not null default 'ميتا بزنس',
  logo_url text,
  news_ticker text not null default 'مرحباً بك في ميتا بزنس',
  whatsapp_support text not null default '967777777777',
  payment_instructions text not null default 'حوّل المبلغ إلى الحسابات الموضحة أدناه ثم ارفع صورة الإيصال.',
  maintenance_message text not null default 'التطبيق متوقف مؤقتاً للصيانة',
  is_app_enabled boolean not null default true,
  primary_color text not null default '#F67952',
  background_color text not null default '#FBFBFD',
  currency text not null default 'ر.ي',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.app_settings
  add column if not exists app_name text not null default 'ميتا بزنس',
  add column if not exists logo_url text,
  add column if not exists maintenance_message text not null default 'التطبيق متوقف مؤقتاً للصيانة',
  add column if not exists primary_color text not null default '#F67952',
  add column if not exists background_color text not null default '#FBFBFD',
  add column if not exists currency text not null default 'ر.ي';

create table if not exists public.banners (
  id uuid primary key default gen_random_uuid(),
  image_url text not null,
  title text,
  link_url text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  icon_url text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.categories(id) on delete set null,
  title text not null,
  description text not null default '',
  price numeric(12,2) not null default 0,
  image_url text,
  input_label text not null default 'رقم الحساب أو المعرف',
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  phone text not null,
  product_id uuid references public.products(id) on delete set null,
  product_title text not null,
  price numeric(12,2) not null default 0,
  target_input text not null,
  receipt_url text,
  status text not null default 'pending'
    check (status in ('pending', 'processing', 'completed', 'cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.admin_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('admin', 'editor', 'viewer')),
  created_at timestamptz not null default now()
);

create table if not exists public.payment_accounts (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  account_number text not null,
  instructions text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.app_settings enable row level security;
alter table public.banners enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.admin_roles enable row level security;
alter table public.payment_accounts enable row level security;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.admin_roles
    where user_id = auth.uid()
      and role in ('admin', 'editor')
  );
$$;

drop policy if exists "Public read app settings" on public.app_settings;
create policy "Public read app settings"
on public.app_settings for select
to anon, authenticated
using (true);

drop policy if exists "Authenticated manage app settings" on public.app_settings;
create policy "Authenticated manage app settings"
on public.app_settings for all
to authenticated
using (true)
with check (true);

drop policy if exists "Public read banners" on public.banners;
create policy "Public read banners"
on public.banners for select
to anon, authenticated
using (is_active = true);

drop policy if exists "Authenticated manage banners" on public.banners;
create policy "Authenticated manage banners"
on public.banners for all
to authenticated
using (true)
with check (true);

drop policy if exists "Public read categories" on public.categories;
create policy "Public read categories"
on public.categories for select
to anon, authenticated
using (is_active = true);

drop policy if exists "Authenticated manage categories" on public.categories;
create policy "Authenticated manage categories"
on public.categories for all
to authenticated
using (true)
with check (true);

drop policy if exists "Public read active products" on public.products;
create policy "Public read active products"
on public.products for select
to anon, authenticated
using (is_active = true);

drop policy if exists "Authenticated manage products" on public.products;
create policy "Authenticated manage products"
on public.products for all
to authenticated
using (true)
with check (true);

drop policy if exists "Guest create orders" on public.orders;
create policy "Guest create orders"
on public.orders for insert
to anon, authenticated
with check (true);

drop policy if exists "Authenticated read and manage orders" on public.orders;
create policy "Authenticated read and manage orders"
on public.orders for all
to authenticated
using (true)
with check (true);

insert into storage.buckets (id, name, public)
values ('meta_assets', 'meta_assets', true)
on conflict (id) do update set public = true;

drop policy if exists "Public read meta assets" on storage.objects;
create policy "Public read meta assets"
on storage.objects for select
to anon, authenticated
using (bucket_id = 'meta_assets');

drop policy if exists "Guest upload meta assets" on storage.objects;
create policy "Guest upload meta assets"
on storage.objects for insert
to anon, authenticated
with check (bucket_id = 'meta_assets');

drop policy if exists "Authenticated manage meta assets" on storage.objects;
drop policy if exists "Authenticated update meta assets" on storage.objects;
drop policy if exists "Authenticated delete meta assets" on storage.objects;

create policy "Authenticated update meta assets"
on storage.objects for update
to authenticated
using (bucket_id = 'meta_assets' and public.is_admin())
with check (bucket_id = 'meta_assets' and public.is_admin());

create policy "Authenticated delete meta assets"
on storage.objects for delete
to authenticated
using (bucket_id = 'meta_assets' and public.is_admin());

drop policy if exists "Authenticated manage app settings" on public.app_settings;
create policy "Admin manage app settings"
on public.app_settings for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Authenticated manage banners" on public.banners;
create policy "Admin manage banners"
on public.banners for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Authenticated manage categories" on public.categories;
create policy "Admin manage categories"
on public.categories for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Authenticated manage products" on public.products;
create policy "Admin manage products"
on public.products for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Authenticated read and manage orders" on public.orders;
create policy "Admin read and manage orders"
on public.orders for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Admins read own role" on public.admin_roles;
create policy "Admins read own role"
on public.admin_roles for select
to authenticated
using (user_id = auth.uid());

alter table public.payment_accounts enable row level security;
drop policy if exists "Public read payment accounts" on public.payment_accounts;
create policy "Public read payment accounts"
on public.payment_accounts for select
to anon, authenticated
using (is_active = true);

drop policy if exists "Admin manage payment accounts" on public.payment_accounts;
create policy "Admin manage payment accounts"
on public.payment_accounts for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

insert into public.app_settings (
  app_name,
  logo_url,
  news_ticker,
  whatsapp_support,
  payment_instructions,
  maintenance_message,
  is_app_enabled,
  primary_color,
  background_color,
  currency
) select
  'ميتا بزنس',
  null,
  'عروض ميتا بزنس الجديدة متوفرة الآن — اطلب خدمتك بكل سهولة',
  '967777777777',
  'التعليمات: حوّل المبلغ إلى حساب بنك الكريمي: 300123456789، ثم ارفع صورة الإيصال هنا. يُرجى إرسال المبلغ الصحيح وكتابة رقم جوالك.',
  'التطبيق متوقف مؤقتاً للصيانة',
  true,
  '#F67952',
  '#FBFBFD',
  'ر.ي'
where not exists (select 1 from public.app_settings);

insert into public.banners (image_url, title, sort_order, is_active)
select image_url, title, sort_order, is_active
from (values
  ('https://images.unsplash.com/photo-1611162617474-5b21e879e113?w=1200', 'عروض السوشيال ميديا', 1, true),
  ('https://images.unsplash.com/photo-1542751371-adc38448a05e?w=1200', 'شحن الألعاب', 2, true),
  ('https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=1200', 'كورسات ودورات', 3, true)
) as seed(image_url, title, sort_order, is_active)
where not exists (select 1 from public.banners);

insert into public.categories (id, name, icon_url, sort_order)
values
  ('10000000-0000-4000-8000-000000000001', 'زيادة متابعين', 'assets/icons/Heart.svg', 1),
  ('10000000-0000-4000-8000-000000000002', 'شحن ألعاب', 'assets/icons/Filter.svg', 2),
  ('10000000-0000-4000-8000-000000000003', 'بطاقات رقمية', 'assets/icons/dress.svg', 3),
  ('10000000-0000-4000-8000-000000000004', 'كورسات', 'assets/icons/shirt.svg', 4)
on conflict (id) do update set
  name = excluded.name,
  icon_url = excluded.icon_url,
  sort_order = excluded.sort_order;

insert into public.products (
  id, category_id, title, description, price, image_url, input_label, is_active
) values
  ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'متابعين انستغرام', 'باقة زيادة متابعين حقيقية بسعر مناسب وبدء سريع.', 5000, 'assets/images/product_0.png', 'رابط الحساب', true),
  ('20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001', 'مشاهدات تيك توك', 'زيادة مشاهدات للفيديوهات باحترافية وسرعة تنفيذ.', 3000, 'assets/images/product_1.png', 'رابط الفيديو', true),
  ('20000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000002', 'شحن فري فاير', 'شحن جواهر فري فاير بأمان عبر رقم الحساب.', 4500, 'assets/images/product_2.png', 'رقم الـ ID', true),
  ('20000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000002', 'شحن ببجي', 'باقة شحن شدات ألعاب ببجي للمحترفين.', 6000, 'assets/images/product_3.png', 'رقم اللاعب', true),
  ('20000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000003', 'بطاقة جوجل بلاي', 'بطاقات رقمية جاهزة للاستخدام الفوري.', 2500, 'assets/images/product_1.png', 'البريد الإلكتروني', true),
  ('20000000-0000-4000-8000-000000000006', '10000000-0000-4000-8000-000000000003', 'بطاقة مايكروسوفت', 'بطاقة شحن رقمية قابلة للاستخدام.', 3500, 'assets/images/product_2.png', 'البريد الإلكتروني', true),
  ('20000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000004', 'كورس التسويق الرقمي', 'تعلم أساسيات التسويق وإدارة الحملات الإعلانية.', 12000, 'assets/images/product_3.png', 'البريد الإلكتروني', true),
  ('20000000-0000-4000-8000-000000000008', '10000000-0000-4000-8000-000000000004', 'كورس برمجة تطبيقات', 'ابدأ رحلتك في بناء تطبيقات الهاتف بفلتر.', 15000, 'assets/images/product_0.png', 'البريد الإلكتروني', true)
on conflict (id) do update set
  title = excluded.title,
  description = excluded.description,
  price = excluded.price,
  image_url = excluded.image_url,
  input_label = excluded.input_label,
  is_active = excluded.is_active;

insert into public.payment_accounts (name, account_number, instructions, sort_order, is_active)
select 'بنك الكريمي', '300123456789', 'حوّل المبلغ ثم ارفع الإيصال', 1, true
where not exists (select 1 from public.payment_accounts);

-- بعد إنشاء حساب المشرف من Authentication > Users، اربط حسابه بهذه العبارة:
-- insert into public.admin_roles (user_id, role)
-- values ('ضع-UUID-المستخدم-هنا', 'admin')
-- on conflict (user_id) do update set role = excluded.role;
