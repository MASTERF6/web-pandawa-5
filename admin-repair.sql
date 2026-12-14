-- PANDAWA 5: perbaikan hak akses database
-- Jalankan seluruh file ini di Supabase SQL Editor pada project Pandawa 5.
-- Aman dijalankan ulang. RLS tetap membatasi data yang boleh diakses.

begin;

-- Hak akses schema dan pemeriksaan admin
grant usage on schema public to anon, authenticated;
grant execute on function public.is_store_admin() to anon, authenticated;
grant execute on function public.lookup_order(text,text) to anon, authenticated;
grant execute on function public.order_is_received(bigint) to anon, authenticated;

-- Katalog publik: pengunjung boleh membaca kategori dan makanan tersedia.
-- Hak tulis hanya diberikan kepada role login; RLS memastikan hanya admin yang lolos.
grant select on table public.categories, public.foods to anon, authenticated;
grant insert, update, delete on table public.categories, public.foods to authenticated;

-- Pengaturan toko boleh dibaca publik, tetapi hanya admin boleh mengubahnya melalui RLS.
grant select on table public.store_settings to anon, authenticated;
grant update on table public.store_settings to authenticated;

-- Pesanan: pelanggan membuat pesanan lewat RPC create_order.
-- Admin membaca dan memperbarui status melalui dashboard.
grant select, update on table public.orders to authenticated;

-- Review: publik boleh melihat review yang lolos policy dan mengirim review.
-- Admin dapat mengelola review serta balasannya.
grant select, insert on table public.reviews to anon, authenticated;
grant update, delete on table public.reviews to authenticated;

-- Request pelanggan: publik hanya boleh mengirim request.
-- Admin dapat membaca dan memperbarui status/balasannya.
grant insert on table public.customer_requests to anon, authenticated;
grant select, update, delete on table public.customer_requests to authenticated;

-- Sequence untuk kolom identity yang dipakai pada insert publik/admin.
grant usage, select on sequence
  public.reviews_id_seq,
  public.customer_requests_id_seq
to anon, authenticated;
grant usage, select on sequence
  public.foods_id_seq,
  public.categories_id_seq
to authenticated;

-- Pastikan fungsi checkout tersedia dan dapat dipanggil oleh pelanggan.
create or replace function public.create_order(p_order jsonb)
returns text
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
  v_order_code text;
begin
  insert into public.orders(
    buyer_name,buyer_phone,fulfillment,delivery_address,maps_url,delivery_note,
    payment_method,payment_proof_path,subtotal,delivery_fee,total,items,order_note
  ) values (
    coalesce(p_order->>'buyer_name',''),
    coalesce(p_order->>'buyer_phone',''),
    coalesce(p_order->>'fulfillment',''),
    coalesce(p_order->>'delivery_address',''),
    coalesce(p_order->>'maps_url',''),
    nullif(p_order->>'delivery_note',''),
    coalesce(p_order->>'payment_method',''),
    nullif(p_order->>'payment_proof_path',''),
    coalesce(nullif(p_order->>'subtotal','')::integer,0),
    coalesce(nullif(p_order->>'delivery_fee','')::integer,0),
    coalesce(nullif(p_order->>'total','')::integer,0),
    coalesce(p_order->'items','[]'::jsonb),
    nullif(p_order->>'order_note','')
  )
  returning order_code into v_order_code;

  return v_order_code;
end;
$$;

revoke all on function public.create_order(jsonb) from public;
grant execute on function public.create_order(jsonb) to anon, authenticated;

-- Daftarkan akun admin Pandawa 5.
insert into public.admins(user_id)
select id
from auth.users
where lower(email) = lower('masterf3526@gmail.com')
on conflict (user_id) do nothing;

-- Minta PostgREST memuat ulang daftar schema/fungsi.
notify pgrst, 'reload schema';



-- Riwayat pesanan: Google Maps dan bukti transfer bersifat opsional.
do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid='public.orders'::regclass
      and contype='c'
      and pg_get_constraintdef(oid) ilike '%maps_url%'
      and pg_get_constraintdef(oid) ilike '%delivery_address%'
  loop
    execute format('alter table public.orders drop constraint %I',c.conname);
  end loop;
end $$;

create or replace function public.validate_order_before_insert()
returns trigger language plpgsql security definer set search_path=public as $$
declare
  item jsonb;
  unit_price integer;
  qty integer;
  calc_sub integer := 0;
  fee integer := 0;
  cfg public.store_settings%rowtype;
begin
  if jsonb_typeof(new.items) <> 'array' or jsonb_array_length(new.items)=0 then
    raise exception 'Keranjang kosong';
  end if;
  for item in select * from jsonb_array_elements(new.items) loop
    select price into unit_price from public.foods
    where id=(item->>'food_id')::bigint and is_available=true;
    if unit_price is null then raise exception 'Menu tidak tersedia'; end if;
    qty := greatest(1,least(99,(item->>'quantity')::integer));
    calc_sub := calc_sub + unit_price * qty;
  end loop;
  select * into cfg from public.store_settings where id=1;
  if new.fulfillment='delivery' then
    fee := coalesce(cfg.delivery_fee,0);
    if length(trim(new.delivery_address))<6 then
      raise exception 'Alamat pengantaran wajib diisi';
    end if;
  else
    fee := 0;
    new.delivery_address := '';
    new.maps_url := '';
  end if;
  if new.payment_method='qris'
     and (not coalesce(cfg.qris_enabled,false) or nullif(cfg.qris_image_url,'') is null) then
    raise exception 'QRIS belum diaktifkan';
  end if;
  new.subtotal := calc_sub;
  new.delivery_fee := fee;
  new.total := calc_sub + fee;
  new.status := case
    when new.payment_proof_path is not null then 'awaiting_verification'
    else 'awaiting_confirmation'
  end;
  return new;
end; $$;

drop function if exists public.lookup_order(text,text);
create function public.lookup_order(p_order_code text,p_buyer_phone text)
returns table(
  id bigint,
  order_code text,
  total integer,
  status text,
  fulfillment text,
  created_at timestamptz,
  payment_method text,
  has_payment_proof boolean
)
language sql security definer set search_path=public as $$
  select o.id,o.order_code,o.total,o.status,o.fulfillment,o.created_at,
         o.payment_method,(o.payment_proof_path is not null)
  from public.orders o
  where upper(o.order_code)=upper(trim(p_order_code))
    and regexp_replace(o.buyer_phone,'[^0-9]','','g')=
        regexp_replace(p_buyer_phone,'[^0-9]','','g')
  limit 1;
$$;
revoke all on function public.lookup_order(text,text) from public;
grant execute on function public.lookup_order(text,text) to anon,authenticated;

create or replace function public.attach_payment_proof(
  p_order_code text,
  p_buyer_phone text,
  p_path text
)
returns boolean
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare changed integer;
begin
  if p_path !~ '^[0-9a-fA-F-]{36}-[a-zA-Z0-9._-]+$' then
    raise exception 'Nama file bukti tidak valid';
  end if;
  if not exists(
    select 1 from storage.objects
    where bucket_id='payment-proofs' and name=p_path
  ) then
    raise exception 'File bukti pembayaran tidak ditemukan';
  end if;
  update public.orders
  set payment_proof_path=p_path,status='awaiting_verification'
  where upper(order_code)=upper(trim(p_order_code))
    and regexp_replace(buyer_phone,'[^0-9]','','g')=
        regexp_replace(p_buyer_phone,'[^0-9]','','g')
    and payment_proof_path is null
    and status in('awaiting_confirmation','awaiting_verification');
  get diagnostics changed = row_count;
  return changed=1;
end;
$$;
revoke all on function public.attach_payment_proof(text,text,text) from public;
grant execute on function public.attach_payment_proof(text,text,text) to anon,authenticated;

-- Foto penyerahan pesanan oleh kurir (opsional).
alter table public.orders add column if not exists delivery_photo_url text;

-- Lookup pelanggan hanya mengembalikan foto penyerahan untuk pesanan dengan kode + nomor HP yang cocok.
drop function if exists public.lookup_order(text,text);
create function public.lookup_order(p_order_code text,p_buyer_phone text)
returns table(id bigint,order_code text,total integer,status text,fulfillment text,delivery_photo_url text)
language sql security definer set search_path=public as $$
 select o.id,o.order_code,o.total,o.status,o.fulfillment,o.delivery_photo_url
 from public.orders o
 where upper(o.order_code)=upper(trim(p_order_code))
 and regexp_replace(o.buyer_phone,'[^0-9]','','g')=regexp_replace(p_buyer_phone,'[^0-9]','','g')
 limit 1;
$$;
revoke all on function public.lookup_order(text,text) from public;
grant execute on function public.lookup_order(text,text) to anon,authenticated;


-- Riwayat pelanggan lintas perangkat dengan PIN 6 digit.
-- Kode pesanan + nomor WhatsApp diperlukan saat pendaftaran PIN pertama kali.
create table if not exists public.customer_history_accounts (
  phone text primary key,
  pin_hash text not null,
  failed_attempts integer not null default 0,
  locked_until timestamptz,
  created_at timestamptz not null default now()
);
alter table public.customer_history_accounts enable row level security;
revoke all on public.customer_history_accounts from anon, authenticated;

create or replace function public.normalize_customer_phone(p_phone text)
returns text language plpgsql immutable
set search_path=public,pg_temp as $$
declare v text;
begin
  v := regexp_replace(coalesce(p_phone,''),'[^0-9]','','g');
  if left(v,1)='0' then v := '62'||substr(v,2);
  elsif left(v,1)='8' then v := '62'||v;
  end if;
  return v;
end;
$$;

create or replace function public.register_customer_history(
  p_buyer_phone text,
  p_order_code text,
  p_pin text
)
returns jsonb language plpgsql security definer
set search_path=public,pg_temp as $$
declare v_phone text; v_hash text; v_attempts integer; v_locked timestamptz;
begin
  v_phone := public.normalize_customer_phone(p_buyer_phone);
  if length(v_phone)<9 then return jsonb_build_object('ok',false,'message','Nomor WhatsApp tidak valid.'); end if;
  if coalesce(p_pin,'') !~ '^[0-9]{6}$' then return jsonb_build_object('ok',false,'message','PIN harus tepat 6 angka.'); end if;
  if not exists (
    select 1 from public.orders o
    where upper(o.order_code)=upper(trim(coalesce(p_order_code,'')))
      and public.normalize_customer_phone(o.buyer_phone)=v_phone
  ) then return jsonb_build_object('ok',false,'message','Kode pesanan dan nomor WhatsApp tidak cocok.'); end if;

  select pin_hash,failed_attempts,locked_until into v_hash,v_attempts,v_locked
  from public.customer_history_accounts where phone=v_phone for update;
  if found then
    if v_locked is not null and v_locked>now() then
      return jsonb_build_object('ok',false,'message','Terlalu banyak percobaan. Coba lagi setelah 15 menit.');
    end if;
    if crypt(p_pin,v_hash)=v_hash then
      update public.customer_history_accounts set failed_attempts=0,locked_until=null where phone=v_phone;
      return jsonb_build_object('ok',true,'message','PIN sudah terdaftar. Riwayat siap dibuka.');
    end if;
    update public.customer_history_accounts
      set failed_attempts=failed_attempts+1,
          locked_until=case when failed_attempts+1>=5 then now()+interval '15 minutes' else null end
      where phone=v_phone;
    return jsonb_build_object('ok',false,'message','Nomor ini sudah memiliki PIN. PIN yang dimasukkan tidak cocok.');
  end if;
  insert into public.customer_history_accounts(phone,pin_hash) values(v_phone,crypt(p_pin,gen_salt('bf')));
  return jsonb_build_object('ok',true,'message','PIN berhasil dibuat.');
end;
$$;

create or replace function public.get_customer_order_history(
  p_buyer_phone text,
  p_pin text
)
returns jsonb language plpgsql security definer
set search_path=public,pg_temp as $$
declare v_phone text; v_hash text; v_attempts integer; v_locked timestamptz; v_orders jsonb;
begin
  v_phone := public.normalize_customer_phone(p_buyer_phone);
  select pin_hash,failed_attempts,locked_until into v_hash,v_attempts,v_locked
  from public.customer_history_accounts where phone=v_phone for update;
  if not found then return jsonb_build_object('ok',false,'message','PIN belum dibuat. Gunakan bagian Buat PIN riwayat dan kode pesanan pertamamu.'); end if;
  if v_locked is not null and v_locked>now() then
    return jsonb_build_object('ok',false,'message','Terlalu banyak percobaan. Coba lagi setelah 15 menit.');
  end if;
  if coalesce(p_pin,'') !~ '^[0-9]{6}$' or crypt(p_pin,v_hash)<>v_hash then
    update public.customer_history_accounts
      set failed_attempts=failed_attempts+1,
          locked_until=case when failed_attempts+1>=5 then now()+interval '15 minutes' else null end
      where phone=v_phone;
    return jsonb_build_object('ok',false,'message','Nomor WhatsApp atau PIN salah. Setelah 5 kali gagal, akses dikunci sementara selama 15 menit.');
  end if;
  update public.customer_history_accounts set failed_attempts=0,locked_until=null where phone=v_phone;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',o.id,'order_code',o.order_code,'total',o.total,'status',o.status,
    'fulfillment',o.fulfillment,'created_at',o.created_at,
    'payment_method',o.payment_method,'has_payment_proof',(o.payment_proof_path is not null),
    'delivery_photo_url',o.delivery_photo_url
  ) order by o.created_at desc),'[]'::jsonb)
  into v_orders
  from public.orders o
  where public.normalize_customer_phone(o.buyer_phone)=v_phone;
  return jsonb_build_object('ok',true,'orders',v_orders);
end;
$$;

revoke all on function public.normalize_customer_phone(text) from public;
revoke all on function public.register_customer_history(text,text,text) from public;
revoke all on function public.get_customer_order_history(text,text) from public;
grant execute on function public.register_customer_history(text,text,text) to anon,authenticated;
grant execute on function public.get_customer_order_history(text,text) to anon,authenticated;

-- Kembalikan kolom lengkap yang dipakai halaman detail lacak pesanan.
drop function if exists public.lookup_order(text,text);
create function public.lookup_order(p_order_code text,p_buyer_phone text)
returns table(
  id bigint,order_code text,total integer,status text,fulfillment text,
  created_at timestamptz,payment_method text,has_payment_proof boolean,
  delivery_photo_url text
)
language sql security definer set search_path=public,pg_temp as $$
  select o.id,o.order_code,o.total,o.status,o.fulfillment,o.created_at,
         o.payment_method,(o.payment_proof_path is not null),o.delivery_photo_url
  from public.orders o
  where upper(o.order_code)=upper(trim(p_order_code))
    and public.normalize_customer_phone(o.buyer_phone)=public.normalize_customer_phone(p_buyer_phone)
  limit 1;
$$;
revoke all on function public.lookup_order(text,text) from public;
grant execute on function public.lookup_order(text,text) to anon,authenticated;

notify pgrst, 'reload schema';

commit;
