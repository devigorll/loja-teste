# Manual do Supabase

> Os nomes de menus mudam com o tempo; se não achar exatamente, use a busca do painel pelo nome em **negrito**. Recursos marcados **(Pro)** dependem do plano pago — confira no seu painel/plano.

## 0. Antes de tudo: backup
1. **Database → Backups**: no plano pago há backups diários (e PITR opcional). No plano gratuito não há download automático: faça um *dump* manual com a CLI do Supabase (`supabase db dump -f backup.sql`, exige `supabase login` e `supabase link`) **ou** exporte pelo **SQL Editor** as tabelas importantes (`Results → Download CSV`).
2. Anote a data/hora. Só continue com o backup em mãos.

## 1. Aplicar as migrações (nesta ordem)
**SQL Editor → New query**, cole **o arquivo inteiro** e clique **Run**. Uma por vez. Pule as que já aplicou.
1. `0013_variant_options.sql` (variações) — se ainda não rodou.
2. `0014_category_images.sql` — se ainda não rodou.
3. **`0015_security_hardening.sql`** (esta auditoria). Resultado esperado: *Success. No rows returned.*
   - Se der erro, a migração é transacional (`begin/commit`): **nada é aplicado**. Copie a mensagem e me envie.
   - Impacto: não apaga nem altera dados de negócio; reduz permissões; cria `audit_log` e `rate_limits`.
   - **Rollback de emergência:** `supabase/rollback/0015_rollback.sql`.

## 2. Verificar (somente leitura)
Rode `supabase/tests/security_audit.sql` (cada bloco diz o ESPERADO). Pontos-chave:
- Bloco 1 → nenhuma tabela sem RLS. Bloco 3 → `anon` só com SELECT em 5 tabelas. Bloco 5 → nenhuma função `SECURITY DEFINER` sem `search_path`. Bloco 6 → `anon` só executa `create_order`, `get_product_badges`, `resolve_store`, `store_is_active`. Bloco 7 → nenhuma política "liberada para todos".

## 3. Testes comportamentais
1. Em **Authentication → Users**, copie o **User UID** de um administrador (e, se tiver, de um usuário comum da mesma loja).
2. Abra `supabase/tests/security_test.sql`, troque `u_admin` (e `u_staff`), rode. Esperado: `RESULTADO: TUDO OK` (o script desfaz tudo; a "exceção" no final é proposital).
3. Rode também os testes de regressão: `isolation_test.sql`, `check_multitenant.sql`, `check_variants.sql`, `check_category_images.sql`.

## 4. Autenticação (Authentication)
Faça cada item e anote o que viu:
1. **Authentication → Sign In / Providers → (User Signups)**: **desligue "Allow new users to sign up"**. Sua equipe é criada por você (próximo item). *Efeito:* ninguém consegue se cadastrar sozinho.
2. **Sign In / Providers → Email**: mantenha **Confirm email** ligado; **Minimum password length: 12**; exija maiúscula, minúscula, número e símbolo (**Password Requirements**). **(Pro)** ative **Prevent use of leaked passwords** (em *Attack Protection*).
3. **Authentication → Attack Protection**: ative **CAPTCHA** (Cloudflare Turnstile é gratuito). Depois de ativar no painel, o login do app precisará enviar o token do CAPTCHA — **me avise antes de ativar**, pois exige uma pequena alteração no login (não feita por não poder testá-la aqui).
4. **Authentication → Rate Limits**: confira os limites de login/e-mail; mantenha os padrões ou mais restritivos. *Efeito:* limita força bruta no login.
5. **Authentication → Multi-Factor**: TOTP deve estar **Enabled** (é o que o app usa). Não precisa de telefone.
6. **Authentication → URL Configuration**: **Site URL** = seu domínio de produção; em **Redirect URLs** deixe só os domínios que você usa (remova curingas desnecessários).
7. **Authentication → Sessions (Pro)**: defina *Time-box* (ex.: 7 dias) e *Inactivity timeout* (ex.: 8 horas) para o painel. No plano gratuito a sessão dura até a renovação do token; o logout do app a revoga.
8. **Authentication → Users**: crie cada pessoa da equipe com **Add user → Create new user** (marque **Auto Confirm User**, senha forte). **Remova usuários que não reconhece.**

## 5. Gerenciar a equipe (agora só por SQL — de propósito)
A 0015 impede alterar `profiles` pela API (um administrador comprometido não consegue se multiplicar/promover). No **SQL Editor**:
```sql
-- Associar/atualizar alguém à loja (já existente desde a 0012)
select public.platform_assign_user('SLUG-DA-LOJA', 'pessoa@email.com', 'Nome da Pessoa', 'staff');  -- 'admin' | 'manager' | 'staff'

-- Desativar um usuário (bloqueia o painel na hora)
update public.profiles set is_active = false
 where id = (select id from auth.users where lower(email) = lower('pessoa@email.com'));
```
Toda mudança fica registrada em **Configurações → Auditoria** (aparece como "sistema / SQL").

## 6. Chaves e API (Project Settings)
1. **Project Settings → API (ou API Keys)**: confira que no Vercel só existem a **URL** e a chave **anon/publishable**. A **`service_role`/secret NUNCA** vai para a Vercel nem para o navegador (o código não a usa).
2. Se alguma chave já foi exposta (print, chat, commit), **gere uma nova** na mesma tela e atualize na Vercel.
3. **Project Settings → Data API (Exposed schemas)**: mantenha apenas `public` (remova `graphql_public` se não usa). 

## 7. Banco e rede
1. **Database → Advisors → Security Advisor** (gratuito): clique **Run**/atualizar e resolva avisos de RLS/funções. Cole aqui o que ficar vermelho.
2. **Project Settings → Database → SSL Configuration**: ative **Enforce SSL on incoming connections**.
3. **Project Settings → Database → Network Restrictions (Pro)**: se só você acessa o banco direto, restrinja por IP (o app usa a API HTTPS, não conexão direta).
4. **Database → Replication/Publications**: confira que `supabase_realtime` contém só `orders`.

## 8. Storage
**Storage → Buckets → media**: deve estar **Public**, *File size limit* **5 MB** e *Allowed MIME types* `image/jpeg, image/png, image/webp, image/avif`. (Se estiver diferente, rode o bloco 9 do `security_audit.sql` e me envie.)
*Opcional (B-08, valide antes):* impedir a **listagem** pública de arquivos mantendo as URLs públicas funcionando:
```sql
-- Teste primeiro: depois de rodar, abra a loja e confira se as imagens carregam.
drop policy if exists public_read_media on storage.objects;
-- Se alguma imagem quebrar, desfaça:
-- create policy public_read_media on storage.objects for select using (bucket_id = 'media');
```

## 9. MFA para você (obrigatório recomendado)
1. No app: **Configurações → Segurança → Verificação em duas etapas → Ativar**; escaneie o QR no Google/Microsoft Authenticator, Authy ou 1Password; digite o código.
2. **Guarde a chave secreta (mostrada abaixo do QR) em local seguro** — é a recuperação se perder o celular. Sem ela, só a remoção do fator por SQL resolve:
   `delete from auth.mfa_factors where user_id = (select id from auth.users where email = 'voce@email.com');`
3. Quando **todos os administradores** tiverem MFA, aplique a imposição no banco seguindo `supabase/optional/enforce_mfa_db.sql` (passos 1→4, com teste e rollback).
4. **Organização:** em **Organization → Security**, exija MFA para membros do painel do Supabase (se disponível no seu plano).

## 10. Monitoramento
- **Logs & Analytics → Auth / API / Postgres**: veja tentativas de login falhas e erros 4xx/5xx. **Reports** mostra picos.
- **Configurações → Auditoria** (no app): ações sensíveis. Revise semanalmente.
- Não cole chaves ou senhas em chats/tickets.
