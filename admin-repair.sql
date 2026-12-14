-- Pandawa 5: perbaikan akses admin
-- Ganti email di bawah dengan email akun admin yang dibuat di Supabase Authentication > Users.
-- Jalankan file ini sekali di Supabase SQL Editor; aman dijalankan ulang.

grant usage on schema public to anon, authenticated;
-- Izinkan sesi login membaca pesanan dan memperbarui status.
-- RLS tetap membatasi baris hanya untuk admin terdaftar.
grant select, update on public.orders to authenticated;
grant execute on function public.is_store_admin() to authenticated;
grant execute on function public.lookup_order(text,text) to anon, authenticated;
grant execute on function public.order_is_received(bigint) to anon, authenticated;

insert into public.admins(user_id)
select id from auth.users
where lower(email) = lower('GANTI_DENGAN_EMAIL_ADMIN')
on conflict (user_id) do nothing;

-- Secure guest checkout: return only the new order code, never expose order rows.
create or replace function public.create_order(p_order jsonb)
returns text
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare v_order_code text;
begin
 insert into public.orders(
  buyer_name,buyer_phone,fulfillment,delivery_address,maps_url,delivery_note,
  payment_method,payment_proof_path,subtotal,delivery_fee,total,items,order_note
 ) values (
  coalesce(p_order->>'buyer_name',''),coalesce(p_order->>'buyer_phone',''),
  coalesce(p_order->>'fulfillment',''),coalesce(p_order->>'delivery_address',''),
  coalesce(p_order->>'maps_url',''),nullif(p_order->>'delivery_note',''),
  coalesce(p_order->>'payment_method',''),nullif(p_order->>'payment_proof_path',''),
  coalesce(nullif(p_order->>'subtotal','')::integer,0),
  coalesce(nullif(p_order->>'delivery_fee','')::integer,0),
  coalesce(nullif(p_order->>'total','')::integer,0),
  coalesce(p_order->'items','[]'::jsonb),nullif(p_order->>'order_note','')
 ) returning order_code into v_order_code;
 return v_order_code;
end;
$$;
revoke all on function public.create_order(jsonb) from public;
grant execute on function public.create_order(jsonb) to anon,authenticated;

-- Meminta PostgREST memuat ulang daftar fungsi setelah semua perubahan.
notify pgrst, 'reload schema';
