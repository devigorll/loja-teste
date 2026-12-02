-- =========================================================
-- TESTE DA IMAGEM DE CATEGORIA (migração 0014)  —  NÃO DEIXA NENHUM DADO NO BANCO
-- Rode no SQL Editor DEPOIS da 0014. Informe o UUID de um usuário da equipe (Authentication > Users).
-- Verifica: a equipe grava image_url nas categorias da PRÓPRIA loja; não consegue alterar as de outra loja;
-- URL absurdamente longa é recusada; o visitante (anon) consegue LER a imagem de categoria ativa.
-- Termina sempre com uma "exceção" proposital para desfazer tudo: leia a mensagem ("RESULTADO: TUDO OK").
-- =========================================================
do $$
declare
  ua uuid := '00000000-0000-0000-0000-000000000000';   -- <<< UUID do usuário da equipe
  sa uuid; mine uuid; other uuid; n int; fails text := ''; got text;
begin
  select store_id into sa from public.profiles where id = ua;
  if sa is null then raise exception 'Informe o UUID de um usuário com perfil em uma loja.'; end if;
  select id into mine  from public.categories where store_id = sa limit 1;
  select id into other from public.categories where store_id <> sa limit 1;   -- pode não existir (loja única)
  if mine is null then raise exception 'A loja precisa ter ao menos uma categoria para este teste.'; end if;

  perform set_config('request.jwt.claims', json_build_object('sub', ua, 'role', 'authenticated')::text, true);
  set local role authenticated;

  update public.categories set image_url = 'https://exemplo.test/media/a.jpg' where id = mine;
  get diagnostics n = row_count;
  if n <> 1 then fails := fails || E'\n - a equipe não conseguiu gravar image_url na própria categoria'; end if;

  if other is not null then
    update public.categories set image_url = 'https://exemplo.test/invasao.jpg' where id = other;
    get diagnostics n = row_count;
    if n <> 0 then fails := fails || E'\n - a equipe alterou categoria de OUTRA loja (isolamento quebrado!)'; end if;
  end if;

  begin
    update public.categories set image_url = repeat('x', 1001) where id = mine;
    fails := fails || E'\n - URL com mais de 1000 caracteres foi aceita';
  exception when check_violation then null; end;

  update public.categories set image_url = null where id = mine;   -- "voltar ao padrão"
  if (select image_url from public.categories where id = mine) is not null then fails := fails || E'\n - não conseguiu voltar ao padrão (NULL)'; end if;

  reset role;
  update public.categories set image_url = 'https://exemplo.test/media/b.jpg', is_active = true where id = mine;
  set local role anon;
  select image_url into got from public.categories where id = mine;
  if got is distinct from 'https://exemplo.test/media/b.jpg' then fails := fails || E'\n - o visitante (anon) não consegue ler image_url de categoria ativa'; end if;
  reset role;

  if fails <> '' then raise exception E'RESULTADO: FALHAS ENCONTRADAS (nada foi gravado):%', fails; end if;
  raise exception 'RESULTADO: TUDO OK — gravação por loja, isolamento, limite de tamanho e leitura pública funcionam. (O teste desfaz tudo; esta "exceção" é proposital.)';
end $$;
