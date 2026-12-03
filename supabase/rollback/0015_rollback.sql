-- =========================================================================================
-- ROLLBACK da 0015 (use só se algo do painel/loja quebrar e você precisar voltar AGORA).
-- Restaura as permissões e políticas anteriores. NÃO apaga audit_log/rate_limits (não atrapalham).
-- Depois de rodar, me envie a mensagem de erro que motivou o rollback para corrigirmos a causa.
-- =========================================================================================
begin;
grant all on all tables in schema public to anon, authenticated;

drop policy if exists tenant_staff_read_categories       on public.categories;
drop policy if exists tenant_staff_update_categories     on public.categories;
drop policy if exists tenant_staff_read_products         on public.products;
drop policy if exists tenant_staff_read_product_variants on public.product_variants;
drop policy if exists tenant_staff_categories       on public.categories;
drop policy if exists tenant_staff_products         on public.products;
drop policy if exists tenant_staff_product_variants on public.product_variants;
drop policy if exists admin_manage_store_profiles   on public.profiles;

create policy tenant_staff_categories on public.categories for all to authenticated
  using (store_id = (select public.current_store_id())) with check (store_id = (select public.current_store_id()));
create policy tenant_staff_products on public.products for all to authenticated
  using (store_id = (select public.current_store_id())) with check (store_id = (select public.current_store_id()));
create policy tenant_staff_product_variants on public.product_variants for all to authenticated
  using (store_id = (select public.current_store_id())) with check (store_id = (select public.current_store_id()));
create policy admin_manage_store_profiles on public.profiles for all to authenticated
  using ((select public.is_admin()) and store_id = (select public.current_store_id()))
  with check ((select public.is_admin()) and store_id = (select public.current_store_id()));

-- as tabelas internas continuam sem acesso direto (como na 0010)
revoke all on public.store_counters, public.store_security, public.rate_limits, public.audit_log from anon, authenticated;
grant select on public.audit_log to authenticated;

-- desativa o limite de pedidos sem mexer na função create_order
create or replace function public.rl_allow(p_bucket text, p_window interval, p_max int)
returns boolean language sql security definer set search_path = public as $$ select true $$;
revoke all on function public.rl_allow(text, interval, int) from public, anon, authenticated;
commit;
