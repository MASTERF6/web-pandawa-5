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

commit;
