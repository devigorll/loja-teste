-- =========================================================
-- TESTE COMPORTAMENTAL DE SEGURANÇA (migração 0015)  —  NÃO DEIXA NENHUM DADO NO BANCO
--
-- Rode no SQL Editor do Supabase DEPOIS da 0015. Age como visitante (anon) e como usuários reais da equipe,
-- tentando fazer o que NÃO deveria ser possível. Informe abaixo:
--   u_admin : UUID de um usuário com papel 'admin'      (Authentication > Users > "User UID")
--   u_staff : (opcional) UUID de um usuário NÃO administrador da MESMA loja
-- Termina SEMPRE com uma "exceção" proposital para desfazer tudo. "RESULTADO: TUDO OK" = passou.
-- =========================================================
do $$
declare
  u_admin uuid := '00000000-0000-0000-0000-000000000000';   -- <<< UUID do administrador
  u_staff uuid := null;                                     -- <<< (opcional) UUID de um não administrador

  sa uuid; fails text := ''; n int; res jsonb; v_prod uuid; v_var uuid; i int; limited_at int := null;
  v_name text := 'ZZ Seguranca ' || substr(gen_random_uuid()::text, 1, 6);
begin
  select store_id into sa from public.profiles where id = u_admin and role = 'admin' and is_active;
  if sa is null then raise exception 'Informe o UUID de um usuário ADMIN ativo em u_admin.'; end if;

  -- ===== A) VISITANTE (anon): só lê o catálogo; nada de dados internos nem de funções do painel
  set local role anon;
  begin perform 1 from public.orders limit 1;            fails := fails || E'\n - A1 visitante leu a tabela orders';          exception when insufficient_privilege then null; end;
  begin perform 1 from public.profiles limit 1;          fails := fails || E'\n - A2 visitante leu a tabela profiles';        exception when insufficient_privilege then null; end;
  begin perform 1 from public.audit_log limit 1;         fails := fails || E'\n - A3 visitante leu o audit_log';               exception when insufficient_privilege then null; end;
  begin perform 1 from public.rate_limits limit 1;       fails := fails || E'\n - A4 visitante leu rate_limits';                exception when insufficient_privilege then null; end;
  begin perform public.is_staff();                       fails := fails || E'\n - A5 visitante executou is_staff()';            exception when insufficient_privilege then null; end;
  begin perform public.confirm_sale(gen_random_uuid(), gen_random_uuid()); fails := fails || E'\n - A6 visitante executou confirm_sale'; exception when insufficient_privilege then null; end;
  begin perform public.adjust_stock(gen_random_uuid(), 'add', 1, null);    fails := fails || E'\n - A7 visitante executou adjust_stock';  exception when insufficient_privilege then null; end;
  begin insert into public.categories (name, slug) values ('x', 'x-seg');  fails := fails || E'\n - A8 visitante inseriu categoria';       exception when insufficient_privilege then null; end;
  begin perform 1 from public.products limit 1; exception when others then fails := fails || E'\n - A9 visitante NÃO consegue ler o catálogo público'; end;
  reset role;

  -- ===== B) ADMINISTRADOR: precisa usar as funções; gravação direta bloqueada
  perform set_config('request.jwt.claims', json_build_object('sub', u_admin, 'role', 'authenticated')::text, true);
  set local role authenticated;

  res := public.admin_save_product(null, jsonb_build_object('name', v_name, 'price', 10, 'status', 'active', 'options', '[]'::jsonb,
          'variants', jsonb_build_array(jsonb_build_object('options', '{}'::jsonb, 'stock', 50))));
  v_prod := (res ->> 'id')::uuid;
  select id into v_var from public.product_variants where product_id = v_prod;
  if v_var is null then fails := fails || E'\n - B0 admin_save_product não criou a variação'; end if;

  begin update public.product_variants set stock = 9999 where id = v_var;  fails := fails || E'\n - B1 estoque alterado direto pela API (sem movimentação)'; exception when insufficient_privilege then null; end;
  begin delete from public.products where id = v_prod;                      fails := fails || E'\n - B2 produto excluído direto pela API';               exception when insufficient_privilege then null; end;
  begin insert into public.products (name, slug, price) values ('x', 'x-seg', 1); fails := fails || E'\n - B3 produto inserido direto pela API';       exception when insufficient_privilege then null; end;
  begin update public.profiles set role = 'admin' where id = u_admin;       fails := fails || E'\n - B4 papel alterado direto pela API';                 exception when insufficient_privilege then null; end;
  begin update public.categories set name = 'hack' where store_id = sa;     fails := fails || E'\n - B5 nome de categoria alterado direto (só image_url é permitido)'; exception when insufficient_privilege then null; end;
  begin update public.orders set total = 0 where store_id = sa;             fails := fails || E'\n - B6 pedido alterado direto';                        exception when insufficient_privilege then null; end;
  begin delete from public.sales where store_id = sa;                       fails := fails || E'\n - B7 venda excluída direto';                        exception when insufficient_privilege then null; end;
  begin perform 1 from public.rate_limits limit 1;                          fails := fails || E'\n - B8 usuário logado leu rate_limits';              exception when insufficient_privilege then null; end;
  begin perform 1 from public.store_security limit 1;                       fails := fails || E'\n - B9 usuário logado leu store_security (hash do código)'; exception when insufficient_privilege then null; end;

  update public.categories set image_url = null where store_id = sa;        -- permitido (troca de imagem)
  if (select stock from public.product_variants where id = v_var) <> 50 then fails := fails || E'\n - B10 estoque mudou sem passar pela função'; end if;

  -- Auditoria: o administrador enxerga o que fez; o hash do código nunca aparece
  select count(*) into n from public.audit_log where label = v_name and table_name = 'products' and action = 'INSERT';
  if n < 1 then fails := fails || E'\n - B11 criação do produto não foi registrada no audit_log'; end if;
  select count(*) into n from public.audit_log where changes::text ilike '%pin_hash%';
  if n <> 0 then fails := fails || E'\n - B12 audit_log contém pin_hash!'; end if;
  begin update public.audit_log set label = 'adulterado';  fails := fails || E'\n - B13 audit_log foi alterado pela API'; exception when insufficient_privilege then null; end;
  begin delete from public.audit_log;                       fails := fails || E'\n - B14 audit_log foi apagado pela API'; exception when insufficient_privilege then null; end;

  -- ===== C) NÃO ADMINISTRADOR (se informado)
  if u_staff is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', u_staff, 'role', 'authenticated')::text, true);
    begin perform public.delete_product(v_prod); fails := fails || E'\n - C1 não administrador excluiu produto';
    exception when others then if sqlerrm not like '%administradores%' then fails := fails || format(E'\n - C1 mensagem inesperada: %s', sqlerrm); end if; end;
    select count(*) into n from public.audit_log;
    if n <> 0 then fails := fails || E'\n - C2 não administrador enxerga o audit_log'; end if;
    begin perform public.set_store_pin('7391', null); fails := fails || E'\n - C3 não administrador alterou o código';
    exception when others then if sqlerrm not like '%administradores%' then fails := fails || format(E'\n - C3 mensagem inesperada: %s', sqlerrm); end if; end;
    perform set_config('request.jwt.claims', json_build_object('sub', u_admin, 'role', 'authenticated')::text, true);
  else
    raise notice 'Bloco C (não administrador) PULADO: informe u_staff para testá-lo.';
  end if;

  -- ===== D) LIMITE DE PEDIDOS DO VISITANTE (10 por origem a cada 10 min)
  reset role;
  perform set_config('request.headers', '{"cf-connecting-ip":"198.51.100.77"}', true);
  set local role anon;
  for i in 1..12 loop
    begin
      perform public.create_order(sa, 'Cliente Teste', null, null, jsonb_build_array(jsonb_build_object('variant_id', v_var, 'quantity', 1)), gen_random_uuid());
    exception when others then
      if sqlerrm like '%Muitos pedidos%' then limited_at := i; exit; end if;
      fails := fails || format(E'\n - D1 erro inesperado no pedido %s: %s', i, sqlerrm); exit;
    end;
  end loop;
  if limited_at is distinct from 11 then fails := fails || format(E'\n - D2 o limite deveria bloquear no pedido 11, bloqueou em: %s', coalesce(limited_at::text, 'nunca')); end if;
  reset role;

  if fails <> '' then raise exception E'RESULTADO: FALHAS ENCONTRADAS (nada foi gravado):%', fails; end if;
  raise exception 'RESULTADO: TUDO OK — visitante isolado, gravação direta bloqueada, papéis respeitados, auditoria ativa e limite de pedidos funcionando. (O teste desfaz tudo; esta "exceção" é proposital.)';
end $$;
