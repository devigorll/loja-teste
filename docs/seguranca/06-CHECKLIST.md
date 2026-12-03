# Checklist final de segurança

Legenda: **[C]** corrigido no código/banco (já vem no ZIP) · **[S]** configuração no Supabase · **[V]** configuração na Vercel · **[M]** ação manual sua.
Marque ✅ só depois de verificar.

## Código e banco (vêm prontos)
- [ ] **[C]** Visitante só lê o catálogo; escrita direta bloqueada em produtos/variações/usuários/pedidos/vendas (0015) — *confirmar com `security_audit.sql` itens 3 e 4*
- [ ] **[C]** Excluir produto, alterar PIN e ver auditoria só para administrador (RPC + RLS + página)
- [ ] **[C]** Toda página do painel confere autorização no servidor (`requireStaff/requireAdmin`) — *`npm run security:check`*
- [ ] **[C]** Limite de pedidos públicos (10/10 min por origem; 300/h por loja)
- [ ] **[C]** Trilha de auditoria (preço, exclusões, usuários, pagamentos, configurações, PIN) sem expor o hash
- [ ] **[C]** CSP + HSTS + anti-enquadramento + `nosniff` + Referrer/Permissions-Policy; `/admin` sem cache
- [ ] **[C]** Erros sem detalhes técnicos; login com mensagem única
- [ ] **[C]** Links externos validados (só http/https); busca escapada; cookies `SameSite=Lax` + `Secure`
- [ ] **[C]** Verificador de segurança no build + 38 testes automatizados

## Supabase
- [ ] **[M]** Backup feito antes das migrações
- [ ] **[M]** Migrações 0013/0014/**0015** aplicadas; `security_audit.sql` e `security_test.sql` → `TUDO OK`
- [ ] **[S]** Cadastro aberto de usuários **desligado**
- [ ] **[S]** Senha mínima 12 + requisitos; (Pro) senhas vazadas bloqueadas
- [ ] **[S]** CAPTCHA no login (e eu ajusto o login) — *recomendado*
- [ ] **[S]** Site URL e Redirect URLs só com seus domínios
- [ ] **[S]** (Pro) Sessão com timebox e inatividade
- [ ] **[S]** Data API expondo só `public`; SSL obrigatório; (Pro) restrição de rede
- [ ] **[S]** Security Advisor sem pendências vermelhas
- [ ] **[S]** Bucket `media`: público, 5 MB, 4 tipos de imagem
- [ ] **[M]** Usuários desconhecidos removidos; equipe gerenciada por `platform_assign_user`
- [ ] **[M]** Chaves: só a anon/publishable fora do Supabase; se alguma secret vazou, **gerada de novo**

## Vercel
- [ ] **[V]** Variáveis só as 2 públicas (+ opcionais); nenhuma `service_role`
- [ ] **[V]** Preview/Development usando **outro** projeto Supabase
- [ ] **[V]** Vercel Authentication nos Previews
- [ ] **[V]** Domínio com HTTPS e redirecionamento www
- [ ] **[V]** Node 20/22; notificações de falha de deploy
- [ ] **[M]** 2FA ligado na sua conta Vercel e GitHub; proteção da branch `main`

## Contas e processos
- [ ] **[M]** MFA ativado para **todos os administradores** (Configurações → Segurança)
- [ ] **[M]** Chave secreta do MFA guardada em local seguro
- [ ] **[M]** Depois do MFA de todos: avaliar `supabase/optional/enforce_mfa_db.sql` (imposição no banco)
- [ ] **[M]** `npm install` → `npm audit --omit=dev` sem alto/crítico → **`package-lock.json` commitado**
- [ ] **[M]** Auditoria revisada semanalmente; `npm audit` mensal; atualizar Next/React quando houver aviso de segurança

## Decisões suas (pendentes)
- [ ] Aumentar o código de autorização para 6 dígitos?
- [ ] Diferenciar `manager` e `staff` (ex.: só `manager+` exporta/vê financeiro)?
- [ ] Evoluir a CSP para *nonce* (requer teste em navegador)?
- [ ] Remover a listagem pública do bucket (item 8 do manual do Supabase)?
