# Relatório de auditoria

**Escopo:** todo o código (`src/`, `scripts/`, `config`), as 15 migrações SQL, políticas RLS, funções, storage e configurações (`next.config.ts`, `vercel.json`, `.npmrc`, `package.json`).
**Arquitetura identificada (lida dos arquivos, não presumida):** Next.js 15 (App Router) + React 19 + Tailwind 4; Supabase (Postgres, Auth, Storage, Realtime) usando **apenas a chave pública (anon)**; sessão por cookies (`@supabase/ssr`); middleware só em `/admin/*`; loja multiloja resolvida pelo domínio; Vercel (região em `vercel.json`).
**Legenda de situação:** ✅ corrigido no código/banco · 🟡 parcial · 🔧 depende de ação sua (manual) · ❓ precisa de validação externa.

## Achados

| ID | Gravidade | Situação | Título |
|---|---|---|---|
| A-01 | **Alto** (confirmado) | ✅ | Gravação direta na API por qualquer membro da equipe (produtos, variações, categorias, usuários) |
| A-02 | **Alto** (confirmado) | ✅ ❓ | Pedido público sem limite de abuso |
| A-03 | **Alto** (a validar) | 🟡 🔧 | Dependências sem lockfile e com faixa mínima desatualizada |
| M-01 | Médio | ✅ | Sem cabeçalhos de segurança (CSP, HSTS, anti-enquadramento…) |
| M-02 | Médio | ✅ | Autorização conferida só no `layout` em 7 páginas do painel |
| M-03 | Médio | ✅ | Mensagens técnicas expostas ao usuário |
| M-04 | Médio | ✅ | Sem trilha de auditoria de ações sensíveis |
| M-05 | Médio | 🟡 🔧 | Sem autenticação multifator (MFA) |
| M-06 | Médio | ✅ | Privilégios padrão amplos para `anon`/`authenticated` e `EXECUTE` aberto em funções auxiliares |
| M-07 | Médio | ✅ | Administradores podiam alterar papéis/usuários via API |
| M-08 | Médio | 🔧 ❓ | Cadastro aberto de usuários no Auth e login sem CAPTCHA (configuração externa) |
| B-01 | Baixo | ✅ | `href` de redes sociais sem validação de esquema |
| B-02 | Baixo | ✅ | Cookies de sessão sem atributos explícitos |
| B-03 | Baixo | ✅ | Curingas de busca (`%`, `_`) e tamanho sem limite |
| B-04 | Baixo | ✅ | Dependência `zod` instalada e sem uso |
| B-05 | Baixo | ✅ | `search_path` não fixado em 3 funções auxiliares |
| B-06 | Baixo | 🔧 | Código de autorização com 4 dígitos |
| B-07 | Informativo | 🔧 | Papéis `manager` e `staff` equivalentes |
| B-08 | Baixo | 🔧 | Listagem pública de arquivos do bucket |

### A-01 — Gravação direta ampla (ALTO, confirmado)
- **Onde:** `0010_multitenant_structure.sql`, políticas `tenant_staff_products`, `tenant_staff_product_variants`, `tenant_staff_categories` (`FOR ALL`) e `admin_manage_store_profiles`.
- **Problema:** as políticas permitiam INSERT/UPDATE/DELETE direto via API a **qualquer** membro ativo da equipe. O front nunca grava assim (usa funções), mas a API aceita.
- **Impacto:** um funcionário comum (ou sessão roubada) poderia excluir produtos mesmo a regra dizendo "só administrador" (`delete_product`), alterar `stock` **sem gerar movimentação** (fraude de estoque sem rastro) e ignorar validações das funções.
- **Correção (0015 §1–2):** privilégios de escrita revogados; políticas de produtos/variações/usuários viram **somente leitura**; categorias só aceitam `UPDATE` da coluna `image_url`; fotos de produto e configurações mantêm o acesso que o painel usa. Toda mudança passa por funções `SECURITY DEFINER` que validam loja, papel e histórico.
- **Efeito colateral intencional:** equipe/papéis passam a ser gerenciados por SQL (`platform_assign_user`, já existente) — ver manual do Supabase.

### A-02 — Pedido público sem limite (ALTO, confirmado)
- **Onde:** `create_order` (anon). O navegador chama o Supabase direto.
- **Impacto:** enchente de pedidos falsos (poluição do painel, custo de banco, ruído para a equipe).
- **Correção (0015 §3, §6):** limite de **10 pedidos/10 min por origem** (IP informado pela Cloudflare) e **300/hora por loja**; recusas por regra não consomem cota.
- **❓ Validação:** a obtenção do IP depende do cabeçalho `cf-connecting-ip` chegar ao PostgREST (não pude confirmar no seu projeto). Se não chegar, o limite por origem é ignorado e **o limite por loja continua** protegendo. O `security_test.sql` (bloco D) confirma o comportamento. Ajuste os números em `create_order` se sua loja receber mais de 300 pedidos/hora.

### A-03 — Dependências (ALTO a validar)
- **Onde:** `package.json` (`next ^15.3.0`, `react ^19.0.0`) e ausência de `package-lock.json`.
- **Problema:** sem lockfile o build não é reproduzível e a faixa permite resolver versões afetadas por falhas públicas conhecidas do Next/React (ex.: bypass de middleware CVE-2025-29927; falhas de RSC de dez/2025). Hoje `npm install` tende a trazer a versão mais nova, mas isso não é garantido.
- **Correção:** mínimos elevados (`next ^15.5.7`, `react/react-dom ^19.1.2`), `zod` removido, `engines.node >= 20.9`, scripts `audit:deps` e `test`.
- **🔧 Sua ação:** `npm install` → `npm audit --omit=dev` → **commitar o `package-lock.json`**. **Não executei `npm audit` (sem rede).** Qualquer resultado dele é a verdade; este relatório não o substitui.
- Observação: `.npmrc` usa `legacy-peer-deps=true` (esconde conflitos de peer). Mantido por compatibilidade; revise quando possível.

### M-01 — Cabeçalhos HTTP (MÉDIO)
- **Antes:** nenhum cabeçalho de segurança. **Agora** (`config/security-headers.mjs` → `next.config.ts`): CSP restritiva (`frame-ancestors 'none'`, `object-src 'none'`, `base-uri/form-action 'self'`, origens só do site e do Supabase, sem `eval` em produção), `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`, `COOP`, HSTS (produção), e `/admin/*` com `no-store` + `noindex`. `poweredByHeader` desligado.
- **Limite honesto:** `script-src` inclui `'unsafe-inline'` porque Next.js/next-themes exigem scripts inline; uma CSP com *nonce* seria mais forte e é a evolução recomendada. Se algo legítimo for bloqueado, defina `CSP_REPORT_ONLY=true` na Vercel (modo só-relatório).

### M-02 — Guarda de autorização (MÉDIO)
- O `layout` do painel conferia a equipe, mas layouts **não** reexecutam em navegações internas; 7 páginas dependiam só disso (e do RLS). Agora **toda** página chama `requireStaff()`/`requireAdmin()` (cacheado por requisição), conferido automaticamente por `scripts/security-check.mjs`.

### M-03 — Erros técnicos expostos (MÉDIO)
- Login mostrava a mensagem crua do Auth (permitia distinguir e-mail inexistente × não confirmado); `acesso-negado` imprimia o erro do banco; formulários e páginas exibiam mensagens do PostgREST. Agora: `friendlyError()`/`loginError()` (mensagem única para credenciais inválidas; detalhe técnico só no log). Regras de negócio em português continuam visíveis.

### M-04 — Auditoria (MÉDIO)
- Estoque e vendas já tinham histórico; **preço, exclusões, usuários, formas de pagamento, configurações e código de autorização não**. Criado `audit_log` (gatilhos), legível **apenas por administradores**, imutável pela API, **sem nunca registrar o hash do código**. Tela: *Configurações → Auditoria*.

### M-05 — MFA (MÉDIO)
- Implementado MFA TOTP **opcional por usuário** (*Configurações → Segurança*), com 2ª etapa no login.
- **Falha minha encontrada e corrigida na revisão:** a 1ª versão usava `nextLevel` (vem do cookie, editável) para decidir se exigia o 2º fator; quem tivesse só a senha poderia adulterar o cookie e pular a tela. Agora usa os fatores devolvidos pelo servidor (`getUser()`) e o `aal` do JWT assinado; o verificador estático barra o retorno do padrão antigo.
- **Limite honesto:** mesmo corrigido, isso é uma barreira de **interface**. A proteção real contra chamadas diretas à API exige impor `aal2` no banco: `supabase/optional/enforce_mfa_db.sql` (**opcional, não testado aqui**, com teste-antes-de-aplicar e rollback). 🔧

### M-06 / M-07 — Privilégios (MÉDIO)
- `anon` tinha todos os privilégios de tabela (só o RLS o segurava) e funções auxiliares (`is_staff`, `current_store_id`…) eram executáveis por visitantes. Agora `anon` só lê as 5 tabelas do catálogo, `authenticated` escreve só onde o painel precisa, funções auxiliares ficam restritas, `search_path` fixado, e papéis de usuário só mudam por SQL.

### M-08 — Auth do Supabase (externo)
- Cadastro aberto, ausência de CAPTCHA, política de senha e limites são configurações do painel do Supabase que **não consigo ver**. O cadastro aberto **não** dá acesso (sem `profiles` não há permissão), mas deve ser desligado. Passo a passo no manual.

### Baixos
- **B-01** `safeHttpUrl` (só http/https, sem credenciais) e `whatsappHref` (só dígitos). **B-02** cookies `SameSite=Lax` + `Secure` em produção. Os cookies do Supabase SSR **não são HttpOnly por desenho** (o navegador precisa lê-los): a defesa contra roubo é impedir XSS (CSP, sem HTML dinâmico). **B-03** `escapeLike` + limite de 80 caracteres. **B-04** `zod` removido. **B-05** `search_path` fixado.
- **B-06** PIN de 4 dígitos tem bloqueio (5 erros → 15 min) e hash bcrypt; aumentar para 6 dígitos é decisão de negócio/UX (não alterei). **B-07** hoje só `admin` tem poderes extras (PIN, excluir produto, auditoria); `manager` e `staff` são equivalentes. **B-08** `public_read_media` permite listar nomes de arquivos do bucket (UUIDs; baixo risco). Remover pode afetar imagens se feito incorretamente, então ficou como **opcional validado por você** (manual do Supabase).

## Verificado e sem problemas (confirmado no código)
- **SQL injection:** nenhuma função usa SQL dinâmico (`EXECUTE`/`format`) com entrada do usuário; o front usa `supabase-js` (parametrizado); não há `.or()`/`.filter()` com texto livre; `ilike` agora escapado.
- **Segredos:** nenhuma `service_role`/chave secreta no código; `.env` contém só URL e chave pública; `.gitignore` cobre `.env`. A chave pública é pública por desenho — a proteção é o RLS.
- **XSS:** zero `dangerouslySetInnerHTML`/`innerHTML`/`eval`; React escapa texto; imagens de categoria validadas (`isValidImageUrl`).
- **CSRF/CORS:** não há *server actions*; escritas vão ao Supabase com token `Authorization` (não cookie), portanto não são forjáveis por outro site; a única rota GET do app (`exportar`) é somente leitura e exige equipe. Não há CORS customizado.
- **CSV:** exportação neutraliza fórmulas (`=`, `+`, `-`, `@`); datas/UUID dos filtros são validados (sem injeção de cabeçalho).
- **Sessão:** middleware valida o usuário no servidor (`getUser()`); logout usa `signOut()` do Supabase (revoga a sessão).
- **Storage:** bucket com limite de 5 MB e só JPG/PNG/WebP/AVIF (SVG não aceito), caminho por loja, sem sobrescrita (`upsert:false`).
- **Multiloja:** RLS por `store_id`, chaves compostas e gatilho que impede trocar a loja de um registro.
- **Realtime:** `orders` publicado, porém sujeito ao RLS (só a equipe da loja recebe).
- **Código de autorização:** bcrypt + bloqueio; hash nunca é lido pela API nem registrado na auditoria.

## O que permanece pendente (resumo)
Rodar `npm audit` e commitar o lockfile · aplicar/validar 0015 no banco · configurações do Supabase (cadastro aberto, CAPTCHA, senha, limites, Security Advisor) · configurações da Vercel (ambientes, proteção de previews) · ativar MFA para administradores e, depois, considerar a imposição no banco · decidir sobre PIN de 6 dígitos e papéis · evoluir CSP para *nonce*.
