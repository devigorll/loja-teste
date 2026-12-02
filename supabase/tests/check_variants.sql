-- =========================================================
-- TESTE DAS VARIAÇÕES E DO ESTOQUE (migração 0013)  —  NÃO DEIXA NENHUM DADO NO BANCO
--
-- Rode no SQL Editor do Supabase DEPOIS de aplicar a migração 0013.
-- Informe abaixo o UUID de um usuário (administrador) de uma loja (Authentication > Users > "User UID").
-- (Opcional) Informe também o código de autorização de 4 dígitos para testar estorno + devolução ao estoque.
--
-- O script age COMO esse usuário, cria um produto de teste e verifica: combinações e rótulos, rejeição de
-- combinações repetidas, conflito de estoque, baixa SÓ da variação vendida, bloqueio de venda acima do
-- estoque e de variação desativada, exclusão protegida por histórico e devolução ao estoque.
-- Ao final ele SEMPRE termina com uma "exceção" para desfazer tudo: leia a mensagem. "RESULTADO: TUDO OK" = passou.
-- =========================================================
do $$
declare
  ua  uuid := '00000000-0000-0000-0000-000000000000';   -- <<< UUID do usuário
  pin text := null;                                     -- <<< (opcional) código de 4 dígitos, ex.: '1234'

  sa uuid; fails text := ''; res jsonb; arr jsonb;
  v_name text := 'ZZ Teste Variantes ' || substr(gen_random_uuid()::text, 1, 6);
  pid uuid; pid2 uuid; v_pm uuid; v_pp uuid; v_bg uuid; v_gg uuid; ord uuid; pm uuid; sale uuid;
  n int; s_before jsonb; s_after jsonb; lbl text; st int;
begin
  select store_id into sa from public.profiles where id = ua;
  if sa is null then raise exception 'Informe o UUID de um usuário que tenha perfil em uma loja.'; end if;

  perform set_config('request.jwt.claims', json_build_object('sub', ua, 'role', 'authenticated')::text, true);
  set local role authenticated;

  -- 1) Cadastro com opções Cor x Tamanho (exemplo do pedido: combinações parciais)
  res := public.admin_save_product(null, jsonb_build_object(
    'name', v_name, 'price', 49.90, 'status', 'active', 'options', jsonb_build_array('Cor', 'Tamanho'),
    'variants', jsonb_build_array(
      jsonb_build_object('options', jsonb_build_object('Cor','Preto','Tamanho','P'),  'stock', 5),
      jsonb_build_object('options', jsonb_build_object('Cor','Preto','Tamanho','M'),  'stock', 12),
      jsonb_build_object('options', jsonb_build_object('Cor','Preto','Tamanho','G'),  'stock', 0),
      jsonb_build_object('options', jsonb_build_object('Cor','Branco','Tamanho','P'), 'stock', 3),
      jsonb_build_object('options', jsonb_build_object('Cor','Branco','Tamanho','M'), 'stock', 10),
      jsonb_build_object('options', jsonb_build_object('Cor','Azul','Tamanho','G'),   'stock', 4))));
  pid := (res ->> 'id')::uuid;

  select count(*) into n from public.product_variants where product_id = pid;
  if n <> 6 then fails := fails || format(E'\n - 1) esperado 6 variações, criou %s', n); end if;
  select id into v_pm from public.product_variants where product_id = pid and label = 'Preto / M';
  select id into v_pp from public.product_variants where product_id = pid and label = 'Preto / P';
  select id into v_bg from public.product_variants where product_id = pid and label = 'Azul / G';
  if v_pm is null or v_pp is null or v_bg is null then fails := fails || E'\n - 1) rótulos (ex.: "Preto / M") não foram gerados'; end if;
  if not exists (select 1 from public.product_variants where id = v_pm and size = 'M' and color = 'Preto') then
    fails := fails || E'\n - 1) os espelhos size/color não foram preenchidos'; end if;
  select sum(stock) into n from public.product_variants where product_id = pid;
  if n <> 34 then fails := fails || format(E'\n - 1) estoque total esperado 34, veio %s', n); end if;
  if (select count(*) from public.stock_movements where product_id = pid and type = 'entry') <> 5 then
    fails := fails || E'\n - 1) deveria haver 5 entradas de "Estoque inicial" (a variação com 0 não gera movimento)'; end if;

  -- 2) Combinação repetida é recusada (mesmo com maiúsculas diferentes)
  begin
    perform public.admin_save_product(null, jsonb_build_object('name', v_name || ' dup', 'price', 10, 'options', jsonb_build_array('Cor'),
      'variants', jsonb_build_array(jsonb_build_object('options', jsonb_build_object('Cor','Preto'), 'stock', 1),
                                    jsonb_build_object('options', jsonb_build_object('Cor','preto'), 'stock', 1))));
    fails := fails || E'\n - 2) combinação repetida foi aceita';
  exception when others then
    if sqlerrm not like '%repetida%' then fails := fails || format(E'\n - 2) mensagem inesperada: %s', sqlerrm); end if;
  end;

  -- 3) Edição na planilha: só a variação alterada gera movimento; conflito de estoque é detectado
  select jsonb_agg(jsonb_build_object('id', id, 'options', options, 'is_active', is_active, 'expected_stock', stock,
                                      'stock', case when id = v_pm then 20 else stock end)) into arr
    from public.product_variants where product_id = pid;
  perform public.admin_save_product(pid, jsonb_build_object('name', v_name, 'price', 49.90, 'status', 'active',
    'options', jsonb_build_array('Cor','Tamanho'), 'variants', arr, 'reason', 'teste'));
  if (select stock from public.product_variants where id = v_pm) <> 20 then fails := fails || E'\n - 3) estoque de Preto / M deveria ser 20'; end if;
  if (select count(*) from public.stock_movements where product_id = pid and type = 'adjustment') <> 1 then
    fails := fails || E'\n - 3) deveria haver exatamente 1 movimento de ajuste'; end if;
  begin  -- "expected_stock" desatualizado (12, mas agora é 20)
    select jsonb_agg(jsonb_build_object('id', id, 'options', options, 'is_active', is_active,
                                        'expected_stock', case when id = v_pm then 12 else stock end,
                                        'stock', case when id = v_pm then 1 else stock end)) into arr
      from public.product_variants where product_id = pid;
    perform public.admin_save_product(pid, jsonb_build_object('name', v_name, 'price', 49.90, 'status', 'active',
      'options', jsonb_build_array('Cor','Tamanho'), 'variants', arr));
    fails := fails || E'\n - 3) conflito de estoque NÃO foi detectado';
  exception when others then
    if sqlerrm not like '%mudou desde%' then fails := fails || format(E'\n - 3) mensagem de conflito inesperada: %s', sqlerrm); end if;
  end;

  -- 4) Produto simples (sem opções)
  res := public.admin_save_product(null, jsonb_build_object('name', v_name || ' simples', 'price', 20, 'options', '[]'::jsonb,
    'variants', jsonb_build_array(jsonb_build_object('options', '{}'::jsonb, 'stock', 4))));
  pid2 := (res ->> 'id')::uuid;
  if (select count(*) from public.product_variants where product_id = pid2 and label = '' and stock = 4) <> 1 then
    fails := fails || E'\n - 4) produto simples deveria ter 1 variação, rótulo vazio e estoque 4'; end if;

  -- 5) Venda: pedido não baixa; confirmação baixa SÓ a variação vendida
  select id into pm from public.payment_methods where store_id = sa and is_active limit 1;
  if pm is null then raise exception 'A loja precisa ter ao menos uma forma de pagamento ativa para este teste.'; end if;
  select jsonb_object_agg(label, stock) into s_before from public.product_variants where product_id = pid;
  res := public.create_order(sa, 'Cliente Teste', null, null, jsonb_build_array(jsonb_build_object('variant_id', v_pm, 'quantity', 2)), gen_random_uuid());
  ord := (res ->> 'id')::uuid;
  if (select stock from public.product_variants where id = v_pm) <> 20 then fails := fails || E'\n - 5) o pedido pendente não deveria baixar estoque'; end if;
  if (res -> 'items' -> 0 ->> 'variant_label') is distinct from 'Preto / M' then fails := fails || E'\n - 5) o pedido deveria guardar o rótulo "Preto / M"'; end if;
  res := public.confirm_sale(ord, pm);
  if (res ->> 'ok') is distinct from 'true' then fails := fails || format(E'\n - 5) confirm_sale falhou: %s', res); end if;
  sale := (res ->> 'sale_id')::uuid;
  select jsonb_object_agg(label, stock) into s_after from public.product_variants where product_id = pid;
  if (s_after ->> 'Preto / M')::int <> 18 then fails := fails || format(E'\n - 5) Preto / M deveria ir de 20 para 18, ficou %s', s_after ->> 'Preto / M'); end if;
  if (s_after - 'Preto / M') <> (s_before - 'Preto / M') then fails := fails || E'\n - 5) OUTRA variação teve o estoque alterado pela venda'; end if;

  -- 6) Não vende acima do estoque da variação (mensagem traz o rótulo) nem variação desativada
  begin
    perform public.create_order(sa, 'Cliente Teste', null, null, jsonb_build_array(jsonb_build_object('variant_id', v_pp, 'quantity', 6)), gen_random_uuid());
    fails := fails || E'\n - 6) pedido acima do estoque (6 > 5) foi aceito';
  exception when others then
    if sqlerrm not like '%Estoque insuficiente%Preto / P%' then fails := fails || format(E'\n - 6) mensagem inesperada: %s', sqlerrm); end if;
  end;
  select jsonb_agg(jsonb_build_object('id', id, 'options', options, 'expected_stock', stock, 'stock', stock,
                                      'is_active', case when id = v_pp then false else is_active end)) into arr
    from public.product_variants where product_id = pid;
  perform public.admin_save_product(pid, jsonb_build_object('name', v_name, 'price', 49.90, 'status', 'active', 'options', jsonb_build_array('Cor','Tamanho'), 'variants', arr));
  begin
    perform public.create_order(sa, 'Cliente Teste', null, null, jsonb_build_array(jsonb_build_object('variant_id', v_pp, 'quantity', 1)), gen_random_uuid());
    fails := fails || E'\n - 6) variação DESATIVADA foi vendida';
  exception when others then
    if sqlerrm not like '%não está mais disponível%' then fails := fails || format(E'\n - 6) mensagem inesperada (desativada): %s', sqlerrm); end if;
  end;

  -- 7) Exclusão: bloqueada se a variação já foi vendida; permitida se nunca apareceu em pedido
  select jsonb_agg(jsonb_build_object('id', id, 'options', options, 'expected_stock', stock, 'stock', stock, 'is_active', is_active)) into arr
    from public.product_variants where product_id = pid and id <> v_bg;
  begin
    perform public.admin_save_product(pid, jsonb_build_object('name', v_name, 'price', 49.90, 'status', 'active', 'options', jsonb_build_array('Cor','Tamanho'),
      'variants', (select jsonb_agg(x) from jsonb_array_elements(arr) x where (x ->> 'id')::uuid <> v_pm), 'delete_variants', jsonb_build_array(v_pm)));
    fails := fails || E'\n - 7) variação com venda foi EXCLUÍDA (deveria ser bloqueada)';
  exception when others then
    if sqlerrm not like '%já aparece em pedidos%' then fails := fails || format(E'\n - 7) mensagem inesperada: %s', sqlerrm); end if;
  end;
  perform public.admin_save_product(pid, jsonb_build_object('name', v_name, 'price', 49.90, 'status', 'active', 'options', jsonb_build_array('Cor','Tamanho'),
    'variants', arr, 'delete_variants', jsonb_build_array(v_bg)));
  if exists (select 1 from public.product_variants where id = v_bg) then fails := fails || E'\n - 7) Azul / G (sem vendas) deveria ter sido excluída'; end if;
  if exists (select 1 from public.stock_movements where variant_id = v_bg) then fails := fails || E'\n - 7) movimentos da variação excluída deveriam sair junto'; end if;

  -- 8) Estorno integral + devolução ao estoque (só se o código de autorização foi informado)
  if pin is null then
    raise notice 'Passo 8 (estorno + devolução ao estoque) PULADO: informe o código em "pin" para testá-lo.';
  else
    res := public.register_sale_adjustment(sale, 'full', null, 'teste', pin);
    if (res ->> 'ok') is distinct from 'true' then fails := fails || format(E'\n - 8) estorno falhou: %s', res);
    else
      res := public.restock_sale(sale, pin);
      if (res ->> 'ok') is distinct from 'true' then fails := fails || format(E'\n - 8) devolução ao estoque falhou: %s', res); end if;
      if (select stock from public.product_variants where id = v_pm) <> 20 then fails := fails || E'\n - 8) Preto / M deveria voltar a 20'; end if;
      begin
        perform public.restock_sale(sale, pin);
        fails := fails || E'\n - 8) a devolução ao estoque rodou DUAS vezes';
      exception when others then
        if sqlerrm not like '%já foram devolvidos%' then fails := fails || format(E'\n - 8) mensagem inesperada (2ª devolução): %s', sqlerrm); end if;
      end;
    end if;
  end if;

  reset role;
  if fails <> '' then raise exception E'RESULTADO: FALHAS ENCONTRADAS (nada foi gravado):%', fails; end if;
  raise exception 'RESULTADO: TUDO OK — cadastro, edição, conflito, baixa por variação, bloqueios e exclusão funcionam. (O teste desfaz tudo ao final; esta "exceção" é proposital.)';
end $$;
