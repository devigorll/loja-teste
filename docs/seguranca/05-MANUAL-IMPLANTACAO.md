# Manual de implantação (substituir a versão antiga pela v0.12)

> A ordem importa: **banco primeiro, depois o código**. Faça num horário calmo.

## 1. Preparação
1. **Backup do banco** (manual do Supabase, item 0) e guarde o ZIP da versão atual.
2. Tenha à mão: seu `.env` (não vem no ZIP), acesso ao Supabase e à Vercel.

## 2. Banco de dados (Supabase)
1. Aplique as migrações pendentes em ordem (manual do Supabase, item 1) — **0015 é a desta auditoria**.
2. Rode `security_audit.sql` e `security_test.sql` (itens 2 e 3 do manual). Se algo falhar, use `rollback/0015_rollback.sql` e me envie a mensagem.
> A 0015 é compatível com a versão anterior do código (que já gravava por funções). A nova tela *Auditoria* só mostra dados depois da 0015.

## 3. Código
1. Extraia `loja-v0.12.zip` numa pasta nova.
2. **Copie seu `.env` (ou `.env.local`) para a raiz** (o ZIP não traz credenciais). Modelo: `.env.local.example`.
3. No terminal, dentro da pasta:
   ```bash
   npm install              # gera o package-lock.json
   npm audit --omit=dev     # anote o resultado; corrija o que for alto/crítico (npm audit fix, ou me envie)
   npm test                 # 38+ testes devem passar
   npm run build            # roda os verificadores de segurança antes; deve concluir sem erro
   ```
4. **Commite também o `package-lock.json`** (versões reproduzíveis).
5. Envie ao repositório conectado à Vercel (ou `vercel --prod`). A Vercel faz o build e publica.

## 4. Vercel
Siga o manual da Vercel: variáveis por ambiente, proteção de previews, domínio/HTTPS.

## 5. Verificação pós-deploy (10 minutos)
| Verificação | Esperado |
|---|---|
| Abrir `/admin` sem login | redireciona para `/admin/login` |
| Login com senha errada | "E-mail ou senha inválidos." (mesma mensagem para qualquer erro) |
| Login correto | painel abre; sem erros vermelhos no Console |
| Configurações → Segurança → ativar MFA com seu celular; sair e entrar | pede o código de 6 dígitos |
| Configurações → Auditoria (só admin) | lista alterações; usuário não-admin **não** vê a aba |
| Editar preço de um produto de teste e abrir Auditoria | aparece "Alterou · Produto · Preço: X → Y" |
| Loja: navegar, abrir produto, adicionar à sacola, enviar pedido | funciona; imagens carregam |
| `curl -I` na loja | cabeçalhos de segurança presentes |
| Admin: upload de foto/imagem de categoria | funciona |
| Venda → estorno → "Devolver itens ao estoque" | funciona (código de autorização) |

## 6. Se algo der errado
- **Painel/loja sem dados ou "permissão negada" inesperada:** rode `rollback/0015_rollback.sql` e me envie a mensagem. O código antigo continua compatível.
- **Página em branco/recursos bloqueados no navegador:** `CSP_REPORT_ONLY=true` na Vercel → Redeploy → me envie o aviso do Console.
- **Build falhou no "security-check":** a mensagem diz o arquivo e a regra violada.
- Voltar o código: na Vercel, **Deployments → versão anterior → ⋯ → Promote to Production**.
