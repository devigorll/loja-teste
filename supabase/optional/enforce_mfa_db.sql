-- =========================================================================================
-- OPCIONAL (recomendado depois que TODOS os administradores ativarem o MFA no painel)
-- IMPOSIÇÃO DO MFA NO BANCO DE DADOS
--
-- POR QUÊ: a tela de verificação do app é uma barreira de INTERFACE. Quem tem só a senha consegue um token
-- "aal1" e poderia chamar a API do Supabase diretamente. Esta imposição faz o próprio banco recusar tudo
-- para usuários que ativaram o MFA enquanto a sessão não tiver concluído o 2º fator (aal2).
-- Usuários SEM MFA ativado continuam funcionando normalmente.
--
-- ATENÇÃO: NÃO foi possível testar isto no ambiente da auditoria. Siga os passos NA ORDEM e pare no 1º erro.
-- Rollback no final do arquivo.
-- =========================================================================================

-- PASSO 1 — crie a função de verificação (não altera nada ainda)
create or replace function public.mfa_ok()
returns boolean language sql stable security definer set search_path = public, auth as $$
  select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
      or not exists (select 1 from auth.mfa_factors f where f.user_id = auth.uid() and f.status = 'verified')
$$;
revoke all on function public.mfa_ok() from public, anon;
grant execute on function public.mfa_ok() to authenticated;

-- PASSO 2 — TESTE no SQL Editor (troque o UUID por o de um administrador que JÁ ativou o MFA):
--   select set_config('request.jwt.claims', '{"sub":"UUID-DO-ADMIN","role":"authenticated","aal":"aal1"}', true);
--   set local role authenticated;  select public.mfa_ok();   -- ESPERADO: false  (aal1 + MFA ativo)
--   select set_config('request.jwt.claims', '{"sub":"UUID-DO-ADMIN","role":"authenticated","aal":"aal2"}', true);
--   select public.mfa_ok();                                   -- ESPERADO: true
--   reset role;
-- Se o passo 2 der ERRO (ex.: "permission denied for table mfa_factors"), PARE: não aplique o passo 3.

-- PASSO 3 — passa a exigir o 2º fator em TODA a cadeia (RLS e funções do painel usam current_store_id())
create or replace function public.current_store_id()
returns uuid language sql stable security definer set search_path = public as $$
  select p.store_id
    from public.profiles p
    join public.stores s on s.id = p.store_id
   where p.id = auth.uid() and p.is_active and s.is_active and public.mfa_ok()
$$;

-- PASSO 4 — confira no painel: entre com um administrador COM MFA (deve funcionar após digitar o código).

-- ROLLBACK (volta ao comportamento anterior imediatamente):
-- create or replace function public.current_store_id()
-- returns uuid language sql stable security definer set search_path = public as $$
--   select p.store_id from public.profiles p join public.stores s on s.id = p.store_id
--    where p.id = auth.uid() and p.is_active and s.is_active
-- $$;
