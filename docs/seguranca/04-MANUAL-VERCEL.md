# Manual da Vercel

> Recursos e limites variam por plano (Hobby gratuito × Pro × Enterprise) e mudam com o tempo. Onde indico **(plano pago)**, confirme no seu painel antes de contar com o recurso. Não presumi o seu plano.

## 1. O que já está no código (não precisa fazer nada)
Cabeçalhos de segurança e CSP (`next.config.ts`), `/admin` sem cache e fora dos buscadores, cookies `Secure` em produção, região `gru1` (`vercel.json`). A Vercel já força **HTTPS** e redireciona HTTP→HTTPS nos domínios.

## 2. Variáveis de ambiente
**Project → Settings → Environment Variables**
| Nome | Valor | Ambientes | Observação |
|---|---|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | URL do projeto | Production (e Preview/Development conforme item 3) | pública por desenho |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | chave **anon/publishable** | idem | **pública**; a segurança está no RLS |
| `STORE_SLUG` | (opcional) slug da loja | conforme necessidade | só se usa modo de loja única |
| `CSP_REPORT_ONLY` | `true` **somente** se a CSP bloquear algo legítimo | Production | rollback rápido; remova depois |

Regras: **nunca** crie variável `NEXT_PUBLIC_*` com segredo (o verificador do build barra nomes suspeitos); **nunca** cadastre `service_role`/secret key (o app não usa). Após alterar variáveis, é necessário **Redeploy** (*Deployments → ⋯ → Redeploy*).

## 3. Separar Production, Preview e Development
Por padrão, deploys de *Preview* (cada branch/PR) usam as mesmas variáveis e, portanto, **o mesmo banco de produção**. Recomendado:
1. Crie um **segundo projeto Supabase** (gratuito) para testes e rode nele as migrações.
2. Em *Environment Variables*, cadastre as duas variáveis **duas vezes**: valores de produção só em **Production**; valores do projeto de teste em **Preview** e **Development** (ao criar a variável, desmarque os ambientes que não valem).
3. Efeito: testes e branches nunca tocam dados reais de clientes.

## 4. Proteção dos deployments
**Project → Settings → Deployment Protection**
1. **Vercel Authentication**: ligue para **Preview Deployments** (só quem tem acesso ao time vê as prévias). Disponível nos planos, incluindo o gratuito (confirme no seu painel).
2. **Password Protection** e **Trusted IPs**: recursos de planos superiores **(plano pago)** — opcionais.
3. Mantenha **Production** público (é a loja).

## 5. Domínios e HTTPS
**Project → Settings → Domains**: adicione seu domínio, deixe o **www → domínio principal** (ou o inverso) como redirecionamento e confirme o cadeado/HTTPS. Depois de **tudo** em HTTPS estável, você pode endurecer o HSTS (ver item 9).

## 6. Firewall e abuso
**Project → Firewall** (nome pode variar): 
- **Attack Challenge Mode**: disponível nos planos; ligue **só durante um ataque** (desafia visitantes suspeitos).
- **Regras personalizadas / limite de requisições (rate limiting)** e bloqueio de IP: a quantidade varia por plano — confira. Se disponível, crie uma regra de limite para `POST` em `/admin/login` e para `/admin/*`.
- O pedido público é limitado **no banco** (10/10 min por origem, 300/h por loja), sem depender da Vercel.

## 7. Funções serverless / build
- Nenhuma variável é impressa nos logs de build. Em **Settings → Environment Variables**, se o seu plano oferecer o tipo **Sensitive**, use-o para segredos (não há segredos neste projeto hoje).
- **Settings → General → Node.js Version**: use **20.x ou 22.x** (o projeto exige ≥ 20.9).
- **Settings → Git**: se o seu plano permitir, exija **commits verificados**; ative proteção de branch no GitHub (revisão obrigatória em `main`) e **2FA na sua conta GitHub e Vercel**.
- O build roda `scripts/verify-structure.mjs` e `scripts/security-check.mjs`: se uma regressão de segurança entrar, **o deploy falha**.

## 8. Logs e monitoramento
**Project → Logs** (runtime) e **Deployments → (deploy) → Logs** (build). Erros técnicos agora vão para o log do servidor (não para a tela do usuário). A retenção varia por plano **(plano pago estende)**. Configure **Settings → Notifications** para falhas de deploy.

## 9. Ajustes finos de cabeçalhos (opcional)
- **HSTS** está com `max-age=31536000` sem `includeSubDomains`/`preload` (seguro). Só adicione `includeSubDomains` se **todos** os subdomínios forem HTTPS; `preload` é irreversível na prática — não use sem certeza.
- **CSP mais forte:** a CSP atual libera scripts *inline* (exigência do Next/next-themes). A evolução recomendada é CSP com *nonce* via middleware; posso implementar numa próxima etapa (precisa ser testada num navegador).
- Teste em produção: `curl -sI https://SEU-DOMINIO | grep -i -E "content-security|strict-transport|x-frame|x-content|referrer|permissions"` ou use **securityheaders.com**.

## 10. Depois do deploy: checagem rápida
1. Abra a loja e o painel com o **Console do navegador (F12 → Console)** aberto: não deve haver erros vermelhos de "Content Security Policy". Se houver, copie a mensagem completa e me envie (ou ative `CSP_REPORT_ONLY=true` e redeploy).
2. Faça login, abra uma venda, faça upload de uma foto, crie um pedido de teste na loja.
