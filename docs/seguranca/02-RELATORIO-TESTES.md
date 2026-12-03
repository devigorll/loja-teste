# Relatório de testes

Nada aqui foi inventado: cada item abaixo foi **executado** ou está marcado como **não executado**.

## Ambiente da auditoria (limitações)
Sem acesso à internet, sem PostgreSQL, sem navegador e sem as dependências do projeto instaladas (`node_modules`). Por isso **não foi possível**: rodar `next build`, abrir a aplicação, executar SQL/RLS num banco real, rodar `npm audit`, testar o fluxo de login/MFA, nem observar a CSP funcionando num navegador.

## ✅ Executados (resultado real)
| Teste | Ferramenta | Resultado |
|---|---|---|
| **38 testes automatizados** (`npm test`) | `node --test` (nativo, sem dependências) | **38 aprovados, 0 falhas** |
| ↳ sanitização de erros (nenhum nome de tabela/coluna/constraint vaza; login com mensagem única) | `tests/security-lib.test.mjs` | ✅ |
| ↳ URLs seguras (`javascript:`, `data:`, `//`, credenciais embutidas, tamanho) e `escapeLike` | idem | ✅ |
| ↳ CSP/cabeçalhos (sem `eval` em produção, sem curinga, origem do Supabase, HSTS só em produção, `/admin` sem cache e `noindex`, modo só-relatório) | `tests/security-headers.test.mjs` | ✅ |
| ↳ SQL **estático** da 0015 (anon só lê 5 tabelas; sem políticas `FOR ALL`/INSERT/UPDATE/DELETE em produtos/variações/usuários; limites no `create_order`; auditoria só-leitura para admin e sem `pin_hash`; `search_path` e `revoke` nas funções novas; rollback restaura políticas antigas) | `tests/security-sql-static.test.mjs` | ✅ |
| ↳ **testes negativos do verificador**: ele PEGA `service_role`, `dangerouslySetInnerHTML`, `eval`, segredo em `NEXT_PUBLIC_`, escrita direta em tabela protegida (inclusive multilinha), página do painel sem guarda, tabela sem RLS, função `SECURITY DEFINER` sem `search_path`/sem `revoke`, e MFA usando `nextLevel` | `tests/security-check.test.mjs` | ✅ |
| ↳ regressão: variantes (combinações, ordem, validação, payload com `expected_stock`), sorteio do hero, descrição da auditoria, rótulo de variação | `tests/regression.test.mjs` | ✅ |
| Verificação estática de segurança no projeto real | `scripts/security-check.mjs` (roda no `prebuild`) | ✅ passou |
| Estrutura do projeto | `scripts/verify-structure.mjs` | ✅ passou |
| Sintaxe TypeScript/TSX de **todos** os arquivos | compilador TypeScript (`transpileModule`) | ✅ sem erros |
| Todos os imports locais resolvem | script Python próprio | ✅ |
| Saída real dos cabeçalhos/CSP | execução de `config/security-headers.mjs` | ✅ conferida |

**Defeitos que os próprios testes/revisão acharam e já corrigi:** (1) o verificador quebrava quando uma pasta não existia; (2) `store_is_active` sem `revoke` explícito (achado pelo verificador); (3) o teste de isolamento antigo assumia "0 linhas" onde agora ocorre "permissão negada"; (4) **minha 1ª implementação de MFA confiava em `nextLevel` (cookie editável)** — corrigida (ver relatório de auditoria, M-05).

## ⛔ NÃO executados (você precisa rodar)
| O quê | Como | Resultado esperado |
|---|---|---|
| Migração 0013, 0014 e **0015** no banco | SQL Editor (manual de implantação) | sem erro |
| `supabase/tests/security_audit.sql` (10 consultas de verificação, só leitura) | SQL Editor | resultados conforme o comentário de cada bloco |
| `supabase/tests/security_test.sql` (visitante, admin, não-admin, auditoria, limite de pedidos) | SQL Editor (informe os UUIDs) | `RESULTADO: TUDO OK` |
| `supabase/tests/isolation_test.sql`, `check_multitenant.sql`, `check_variants.sql`, `check_category_images.sql` (regressão) | SQL Editor | `OK` / `TUDO OK` |
| `npm install` + `npm audit --omit=dev` | terminal | 0 vulnerabilidades altas/críticas; **commitar o lockfile** |
| `npm run build` | terminal | build sem erro (roda os 2 verificadores antes) |
| Teste manual no navegador: login, painel, loja, pedido, upload, MFA, CSP | checklist | sem erros no console |
| Cabeçalhos em produção | `curl -I https://SEU-DOMINIO` ou securityheaders.com | cabeçalhos presentes |

## Cobertura de cada requisito pedido (o que prova o quê)
- *Anônimo não acessa operações privadas / usuário sem privilégio não faz ação admin:* **estático** (testes SQL estáticos + verificador) ✅; **comportamental** em `security_test.sql` (blocos A, B, C) ⛔ pendente de execução.
- *RLS:* `security_audit.sql` (itens 1–8) ⛔ + `isolation_test.sql` ⛔.
- *Validação / endpoints:* validações do servidor já existem nas funções SQL (execução ⛔); filtros do front validados (código lido).
- *Regressão de funcionalidades:* lógica pura ✅; fluxo completo com banco ⛔ (`check_variants.sql`).
- *Dependências:* ⛔ (`npm audit`).

## Limitações da auditoria
Revisão feita por leitura de código e SQL e por testes locais; não substitui um teste de invasão real, nem a revisão das configurações privadas do Supabase/Vercel (cobertas por manuais). Não é garantia de invulnerabilidade.
