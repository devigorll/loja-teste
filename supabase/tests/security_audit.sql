-- =========================================================
-- AUDITORIA DE SEGURANÇA DO BANCO (somente leitura — não altera nada)
-- Rode no SQL Editor do Supabase. Cada bloco explica o que esperar. Cole o resultado se algo vier diferente.
-- =========================================================

-- 1) Tabelas do schema public SEM RLS.            ESPERADO: nenhuma linha.
select c.relname as tabela_sem_rls
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity;

-- 2) Tabelas com RLS e SEM nenhuma política (ninguém acessa pela API).
--    ESPERADO: store_counters, store_security, rate_limits (e audit_log só se você removeu a política).
select c.relname as tabela_sem_politica
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'r' and c.relrowsecurity
   and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname);

-- 3) O que o visitante (anon) pode fazer em tabelas.   ESPERADO: só SELECT em
--    categories, product_images, product_variants, products, store_settings.
select table_name, privilege_type from information_schema.role_table_grants
 where grantee = 'anon' and table_schema = 'public' order by 1, 2;

-- 4) Escritas do usuário logado (authenticated).        ESPERADO: INSERT/UPDATE/DELETE só em product_images;
--    UPDATE em categories (apenas coluna image_url) e em store_settings. Nenhum TRUNCATE.
select table_name, privilege_type from information_schema.role_table_grants
 where grantee = 'authenticated' and table_schema = 'public' and privilege_type <> 'SELECT' order by 1, 2;
select table_name, column_name, privilege_type from information_schema.column_privileges
 where grantee = 'authenticated' and table_schema = 'public' and privilege_type = 'UPDATE' and table_name = 'categories';

-- 5) Funções SECURITY DEFINER SEM search_path fixo.     ESPERADO: nenhuma linha.
select p.oid::regprocedure as funcao_sem_search_path
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.prosecdef and (p.proconfig is null or not exists (select 1 from unnest(p.proconfig) c where c like 'search_path=%'));

-- 6) Funções que o VISITANTE (anon) consegue executar.  ESPERADO (somente estas):
--    create_order, get_product_badges, resolve_store, store_is_active.
select p.oid::regprocedure as executavel_por_anon
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute') order by 1::text;

-- 7) Políticas que liberam tudo (using true) ou para PUBLIC.   ESPERADO: nenhuma linha.
select tablename, policyname, cmd, roles, qual
  from pg_policies
 where schemaname = 'public' and (qual = 'true' or with_check = 'true' or 'public' = any(roles));

-- 8) Políticas de ESCRITA existentes (revise: devem ser poucas e sempre por loja).
select tablename, policyname, cmd, roles from pg_policies
 where schemaname = 'public' and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL') order by 1, 2;

-- 9) Storage: limites do bucket e políticas.           ESPERADO: bucket 'media' com 5242880 bytes e 4 tipos de imagem.
select id, public, file_size_limit, allowed_mime_types from storage.buckets;
select policyname, cmd, roles from pg_policies where schemaname = 'storage' and tablename = 'objects';

-- 10) Usuários da equipe e papéis (confira se só quem deve está ativo).
select p.full_name, p.role, p.is_active, u.email, u.last_sign_in_at
  from public.profiles p join auth.users u on u.id = p.id order by p.role, p.full_name;
