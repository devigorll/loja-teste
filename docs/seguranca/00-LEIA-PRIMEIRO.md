# Segurança — v0.12 (auditoria e fortalecimento)

Este pacote contém a auditoria completa, as correções aplicadas no código e no banco, os testes e os manuais das configurações que dependem de você (Supabase e Vercel).

## Leia nesta ordem
| # | Documento | Para quê |
|---|---|---|
| 1 | `01-RELATORIO-AUDITORIA.md` | Vulnerabilidades, gravidade, correções e pendências |
| 2 | `02-RELATORIO-TESTES.md` | O que foi testado, com que ferramenta, o que **não** pôde ser testado |
| 3 | `05-MANUAL-IMPLANTACAO.md` | Como substituir a versão antiga e subir (ordem importa) |
| 4 | `03-MANUAL-SUPABASE.md` | Passo a passo no painel do Supabase + SQL |
| 5 | `04-MANUAL-VERCEL.md` | Passo a passo no painel da Vercel |
| 6 | `06-CHECKLIST.md` | Lista final para você marcar |

## Resumo em 10 linhas
- **Nenhuma vulnerabilidade crítica confirmada**: não há `service_role` no código, segredos no repositório, SQL dinâmico, nem HTML inseguro.
- **2 achados altos confirmados**: (1) qualquer membro da equipe conseguia gravar direto na API em produtos/variações (burlando a regra "só admin exclui" e o histórico de estoque); (2) o pedido público não tinha limite contra abuso. Ambos corrigidos na migração `0015`.
- **1 achado alto a validar**: dependências (Next/React sem lockfile). Faixas mínimas seguras definidas; **você precisa rodar `npm install` + `npm audit`** (não havia rede aqui).
- Cabeçalhos de segurança/CSP, guarda de autorização em todas as páginas, erros sem detalhes técnicos, trilha de auditoria, MFA opcional e links seguros foram implementados.
- **Não foi possível executar** neste ambiente: o banco (SQL), o build do Next, o navegador e `npm audit`. Scripts de teste prontos para você rodar estão em `supabase/tests/`. Detalhes no relatório de testes.
- Nada garante que o sistema seja "100% seguro": é uma redução relevante de risco, com pendências listadas.

## Arquivos novos importantes
`supabase/migrations/0015_security_hardening.sql` · `supabase/rollback/0015_rollback.sql` · `supabase/optional/enforce_mfa_db.sql` · `supabase/tests/security_audit.sql` · `supabase/tests/security_test.sql` · `config/security-headers.mjs` · `scripts/security-check.mjs` · `tests/*.test.mjs` · `src/lib/security/*`
