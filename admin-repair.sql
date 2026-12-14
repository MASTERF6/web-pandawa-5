-- Pandawa 5: perbaikan akses admin
-- Ganti email di bawah dengan email akun admin yang dibuat di Supabase Authentication > Users.
-- Jalankan file ini sekali di Supabase SQL Editor; aman dijalankan ulang.

grant usage on schema public to anon, authenticated;
grant execute on function public.is_store_admin() to authenticated;
grant execute on function public.lookup_order(text,text) to anon, authenticated;
grant execute on function public.order_is_received(bigint) to anon, authenticated;

insert into public.admins(user_id)
select id from auth.users
where lower(email) = lower('GANTI_DENGAN_EMAIL_ADMIN')
on conflict (user_id) do nothing;

-- Meminta PostgREST memuat ulang daftar fungsi setelah perubahan.
notify pgrst, 'reload schema';
