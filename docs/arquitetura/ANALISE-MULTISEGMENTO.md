# Análise de arquitetura — plataforma multiempresa e multissegmento

**Status: PROPOSTA PARA APROVAÇÃO. Nenhuma migração foi criada, nenhuma tabela foi alterada.**
Base da análise: leitura das 15 migrações SQL, das funções (`dashboard_summary`, `confirm_sale`, `list_sales`…), das políticas RLS e do front. Tudo abaixo que descreve "o que existe hoje" foi lido no código; o que descreve "o que fazer" é recomendação.

---

## 0. Resumo executivo

1. **É viável** manter **um único banco** para os dois segmentos. O isolamento que você já tem (`store_id` em toda tabela + RLS + chaves compostas) é exatamente a base certa. Ele isola **empresas (tenants)**, não "tipos de negócio": uma assistência e uma loja de roupas já são lojas diferentes e **já não enxergam os dados uma da outra**.
2. O que falta é só: (a) dizer **qual segmento/módulos** cada empresa usa, (b) um **cadastro de clientes de verdade**, (c) as **tabelas de Ordem de Serviço (OS)**, (d) **integrar a OS ao financeiro e ao estoque** já existentes.
3. **Correção importante sobre o seu briefing:** hoje **não existe cadastro/gerenciamento de clientes**. O "cliente" é só `customer_name` + `customer_phone` copiados dentro de cada pedido (`orders`). Não há tabela `customers` nem tela de clientes. Para a assistência isso é indispensável, e a loja de roupas também se beneficia.
4. **Recomendação:** núcleo compartilhado em `public` (o que já existe) + módulo de assistência em tabelas **novas e aditivas** no mesmo schema, ligado por **módulos habilitados por empresa**, e **uma segunda aplicação** (front) para a assistência no mesmo projeto Supabase. Sem banco separado, sem duplicar estoque/vendas/financeiro.
5. Só **uma** alteração existente tem risco real: permitir que `sales` (vendas) represente também o pagamento de uma OS. As demais são aditivas e não afetam a loja de roupas. Há uma alternativa mais conservadora (seção 3.4).

---

## 1. Como o banco está hoje (fatos)

### 1.1 Isolamento multiloja (migração 0010)
- Tabela `stores` (`id`, `slug`, `name`, `custom_domain`, `is_active`). **Não há campo de segmento/tipo de negócio.**
- **Toda** tabela de negócio tem `store_id NOT NULL`: `profiles, categories, products, product_images, product_variants, stock_movements, payment_methods, orders, order_items, sales, financial_transactions, sale_adjustments, order_events, store_settings, store_security`.
- **Chaves estrangeiras compostas** `(id, store_id)`: um registro não consegue apontar para dado de outra empresa. **Triggers** impedem trocar a empresa de um registro.
- **RLS** pela função `current_store_id()`, que vem de `profiles.store_id` (**1 usuário = 1 empresa**). O público (`anon`) só lê o catálogo.
- A empresa é descoberta por domínio/slug em `resolve_store(slug, host)`.
- Contador de pedidos **por empresa** (`store_counters.next_order_number`).
- Auditoria (`audit_log`), limite de abuso (`rate_limits`) e MFA já existem após a v0.12.

### 1.2 O que cada área do negócio usa
| Área | Tabelas | Observação |
|---|---|---|
| Catálogo | `categories, products, product_images, product_variants` | Variações flexíveis (opções livres) desde a v0.10 |
| Estoque | `product_variants.stock`, `stock_movements` | Tipos: `entry, exit, adjustment, sale, refund`; `order_id` **sem FK** |
| Pedidos | `orders, order_items, order_events` | Pedido do site = "possível venda"; **cliente = texto no pedido** |
| Vendas/financeiro | `sales, financial_transactions, sale_adjustments, payment_methods` | `sales.order_id` é **NOT NULL e UNIQUE** → toda venda nasce de um pedido |
| Equipe/segurança | `profiles, store_security, audit_log` | Papéis: `admin, manager, staff` |
| Relatórios | `dashboard_summary, cash_summary, revenue_history, list_sales` | `revenue_history` lê **só** `financial_transactions` (livro-caixa único) |

---

## 2. Arquitetura recomendada

### 2.1 Princípio: "núcleo da plataforma" + "módulos verticais"
```
                 ┌────────────────────────── NÚCLEO (compartilhado) ──────────────────────────┐
 tenant          │ stores · business_segments · store_modules · profiles · customers(NOVA)       │
                 │ store_settings · store_security · audit_log · rate_limits · store_sequences    │
                 ├───────────────────── COMÉRCIO (já existe, reutilizado) ──────────────────────┤
                 │ categories · products · variants · stock_movements · orders · sales ·         │
                 │ financial_transactions · sale_adjustments · payment_methods                   │
                 ├──────────────── MÓDULOS VERTICAIS (aditivos, ligados por store_modules) ──────┤
                 │ [apparel] = o que já existe (nada muda)                                       │
                 │ [service_orders] = devices · service_orders · items · events · statuses · …   │
                 └───────────────────────────────────────────────────────────────────────────────┘
```
- **Segmento** = um "modelo" que define quais módulos a empresa recebe ao ser criada (`apparel` → catálogo, estoque, vendas; `phone_repair` → clientes, OS, estoque de peças, vendas/financeiro).
- **Módulo habilitado** (`store_modules`) é a fonte da verdade do que a empresa pode usar. Uma assistência que também vende acessórios simplesmente tem os dois módulos. Isso evita travar o negócio num "tipo" rígido.

### 2.2 Onde ficam as tabelas novas: `public` com nomes por domínio (recomendado)
| Opção | Prós | Contras | Veredito |
|---|---|---|---|
| **A. Tudo em `public`, nomes por domínio** (`service_orders`, `devices`…) | Mesma configuração de API, RLS, testes, auditoria e verificador de segurança que já usamos; zero configuração nova no Supabase | Superfície maior no mesmo schema | **Recomendada agora** |
| B. Schema por módulo (`repair.*`) | Fronteira mais limpa | Exige expor o schema na Data API, privilégios por schema, `.schema()` no cliente, adaptar scripts/tests | Considerar quando houver ≥ 3 segmentos |
| C. Banco/projeto separado por segmento | Isolamento total | Duplica Auth, estoque, financeiro, custo e operação — **é o que você quer evitar** | Descartada |

Também **descartado**: reaproveitar `orders` com um "tipo = serviço". Misturaria máquinas de estado e relatórios diferentes e geraria `if` em tudo. A OS tem ciclo de vida próprio.

### 2.3 Duas aplicações, um projeto Supabase
- **App Loja** (o que existe) e **App Assistência** (novo): front-ends diferentes, identidade própria, **mesmo projeto Supabase**, **projetos Vercel separados** (domínios, variáveis, CSP próprios).
- Cada app, ao resolver a empresa por domínio, **confere `stores.segment`/módulos** e recusa empresas de outro segmento (ex.: app Assistência mostra "não encontrada" para uma loja de roupas). Defesa em profundidade; a proteção real continua no banco.
- Código compartilhado: começar **copiando** os utilitários estáveis (clientes Supabase, cabeçalhos de segurança, `friendlyError`, componentes do painel) e só extrair para um pacote comum (`packages/core`, monorepo) quando houver o terceiro segmento ("regra de três"). Mover o projeto atual para monorepo agora traria risco sem ganho imediato.

---

## 3. Banco de dados: o que reaproveitar, o que criar, o que alterar

### 3.1 Reaproveitamento (tabela por tabela)
| Tabela existente | Assistência reutiliza? | Mudança necessária |
|---|---|---|
| `stores`, `store_settings`, `store_security`, `audit_log`, `rate_limits` | **Sim, sem mudar estrutura** | `stores` ganha `segment` (aditivo) |
| `profiles` (equipe, MFA, papéis) | **Sim** | Novo papel `technician` (aditivo) |
| `categories`, `products`, `product_images`, `product_variants` | **Sim** (peças, acessórios, películas) | Opcional: `products.cost_price` (margem das peças) |
| `stock_movements` | **Sim** (baixa de peças na OS) | Novo tipo `service_use` + coluna `service_order_id` (aditivos) |
| `payment_methods`, `financial_transactions`, `sale_adjustments` | **Sim** (recebimento, estorno, desconto retroativo da OS) | Nenhuma |
| `sales` | **Sim**, para a OS entrar no mesmo financeiro | **Alteração relevante** (3.4) |
| `orders`, `order_items`, `order_events` | Só para **vender produtos** na assistência | Opcional: `orders.customer_id` |
| `dashboard_summary`, `cash_summary`, `list_sales` | Parcial (a parte de receita) | Estender para OS (3.4) |

### 3.2 Tabelas novas — núcleo
| Tabela | Finalidade |
|---|---|
| `business_segments` | Catálogo de segmentos (`apparel`, `phone_repair`, futuros) e seus módulos padrão |
| `store_modules` | `(store_id, module, enabled)`: o que cada empresa pode usar. Função `store_has_module(store_id, 'service_orders')` usada pelas políticas e funções |
| `customers` | **Cadastro de clientes compartilhado**: nome, telefone (normalizado, único por empresa), e-mail, documento opcional, observações. Beneficia loja e assistência |
| `store_sequences` | `(store_id, key, next_value)`: numeração por empresa e por tipo (`order`, `service_order`). Substitui o "um contador por empresa" sem tocar no atual |
| `store_module_settings` | `(store_id, module, config jsonb)`: configurações do módulo (prazo de garantia padrão, rodapé impresso da OS) sem poluir `store_settings` com colunas de um só segmento |

### 3.3 Tabelas novas — módulo Ordens de Serviço
| Tabela | Campos principais (mapeados do seu briefing) |
|---|---|
| `devices` | `customer_id`, `brand`, `model`, cor, IMEI/serial, acessórios deixados (carregador, capa, chip). **Um cliente tem vários aparelhos**, e o aparelho tem histórico de reparos/garantia |
| `service_statuses` | Status por empresa com `key` de sistema (estável), `label` editável, `position`, `kind` (`open`/`waiting`/`done`/`closed`) |
| `service_orders` (a OS) | `code` (OS-1001, por empresa), `customer_id`, `device_id`, `status_id`, **problema relatado**, **descrição do defeito**, **diagnóstico técnico**, **serviço a realizar**, `labor_amount` (**valor do serviço**), `parts_amount` (**valor das peças**, calculado dos itens), `discount`, `total`, `opened_at`, `estimated_completion_at`, `completed_at`, `delivered_at`, `cancelled_at`, **observações**, `technician_id`, `source` (`admin`/`site`), `budget_approved_at`, `warranty_days`, `parent_service_order_id` (retorno em garantia), `tracking_token` |
| `service_order_items` | Linhas da OS: `kind` (`part`/`service`/`other`), `variant_id` (peça do estoque, opcional), descrição (cópia/snapshot), qtd, preço, custo. **Várias peças e vários serviços por OS** |
| `service_order_events` | Linha do tempo (mudança de status, orçamento enviado/aprovado, notas), `created_by`, `visible_to_customer` |
| `service_order_attachments` | Fotos de entrada/saída (Storage `media/<store>/service-orders/<os>/…`, mesma política de pasta por empresa) |
| `service_catalog` *(fase posterior)* | Serviços padrão com preço sugerido (troca de tela, bateria…) |

**Por que itens em tabela própria** (em vez de colunas "peças" e "serviço" na OS): permite várias peças/serviços, baixa de estoque por peça, margem por item e o total sempre **calculado**, nunca digitado.

### 3.4 Alterações em tabelas existentes (motivo e impacto)
| # | Alteração | Motivo | Risco / impacto na loja de roupas |
|---|---|---|---|
| 1 | `stores.segment` (NOT NULL, FK, **backfill = `apparel`**) | Identificar o segmento | **Nenhum.** Todas as lojas atuais viram `apparel` |
| 2 | `app_role` + valor `technician` | Técnico que só vê/edita OS | **Nenhum** (acrescentar valor a enum não afeta existentes) |
| 3 | `stock_movement_type` + `service_use`; `stock_movements.service_order_id` (nullable + FK composta) | Baixa/devolução de peças da OS com histórico | **Nenhum** (colunas/valores novos, nulos nas linhas atuais) |
| 4 | `orders.customer_id` (nullable) + *backfill opcional por telefone* | Ligar pedidos ao cliente cadastrado | **Baixo.** Opcional; texto atual continua valendo |
| 5 | `products.cost_price` (nullable) | Margem de peças/acessórios | **Nenhum** |
| 6 | **`sales`: `order_id` passa a aceitar NULL + nova `service_order_id`, com `CHECK` "exatamente um dos dois"** | A OS paga entrar no **mesmo** financeiro (estorno, desconto retroativo, código de autorização, exportação, dashboard) | **Médio.** Telas/funções que fazem `sales JOIN orders` (`list_sales`, detalhe/exportação de vendas) precisam de `LEFT JOIN`. Mitigação: testes de regressão antes/depois; toda venda atual continua com `order_id` preenchido |

**Alternativa mais conservadora para a alteração 6:** não tocar em `sales`; a OS grava só em `financial_transactions` (que já aceita `sale_id` nulo) com `service_order_id`. `revenue_history` continuaria correto, mas estorno/desconto retroativo e as telas de vendas precisariam de uma versão paralela para OS (**duplicaria lógica**). Recomendo a alteração 6 (menos código, uma única verdade financeira), com a ressalva do teste de regressão; a decisão é sua.

---

## 4. Modelo de relacionamento (DER simplificado)

Legenda: **[NOVA]** tabela nova · **[+col]** coluna acrescentada a tabela existente · sem marca = já existe.

```mermaid
erDiagram
  business_segments ||--o{ stores : "segment [+col]"
  stores ||--o{ store_modules : "NOVA"
  stores ||--o{ profiles : "equipe"
  stores ||--o{ customers : "NOVA"
  stores ||--o{ store_sequences : "NOVA"

  customers ||--o{ devices : "NOVA"
  customers ||--o{ service_orders : "NOVA"
  customers |o--o{ orders : "customer_id [+col]"
  devices ||--o{ service_orders : ""
  profiles |o--o{ service_orders : "técnico"
  service_statuses ||--o{ service_orders : "NOVA"

  service_orders ||--o{ service_order_items : "NOVA"
  service_orders ||--o{ service_order_events : "NOVA"
  service_orders ||--o{ service_order_attachments : "NOVA"
  service_orders |o--o| service_orders : "retorno em garantia"
  product_variants |o--o{ service_order_items : "peça do estoque"
  product_variants ||--o{ stock_movements : "service_order_id [+col]"
  service_orders |o--o{ stock_movements : "baixa de peças"

  orders ||--o{ order_items : ""
  orders |o--o| sales : "order_id (agora opcional)"
  service_orders |o--o| sales : "service_order_id [+col]"
  sales ||--o{ financial_transactions : ""
  sales ||--o{ sale_adjustments : ""
  products ||--o{ product_variants : ""
  categories ||--o{ products : ""
```

Versão em texto (com a regra "toda tabela tem `store_id`"):
```
business_segments ──< stores ──< store_modules                      (qual app/módulos a empresa usa)
                        │
                        ├──< profiles (equipe: admin · manager · staff · technician*)
                        ├──< customers* ──┬──< devices* ──┐
                        │                 │               ├──< service_orders* ──┬──< service_order_items* ──> product_variants
                        │                 └───────────────┘        │             ├──< service_order_events*
                        │                                            │             └──< service_order_attachments*
                        │                                            └── 0..1 ──> sales ──< financial_transactions
                        ├──< products ──< product_variants ──< stock_movements (+service_order_id*)
                        └──< orders ──< order_items ; orders ── 0..1 ──> sales      (* = novo)
```

---

## 5. Segurança e isolamento

### 5.1 Entre empresas (e, portanto, entre segmentos)
- **Toda tabela nova segue o mesmo molde**: `store_id NOT NULL`, **chaves compostas `(id, store_id)`**, trigger "não troca de empresa", RLS `store_id = current_store_id()`, `anon` **sem acesso**. O verificador de segurança (`scripts/security-check.mjs`) já **reprova o build** se uma tabela nova ficar sem RLS ou se uma função `SECURITY DEFINER` ficar sem `search_path`/`revoke`.
- Uma assistência **não acessa** dados de loja de roupas e vice-versa **porque são empresas diferentes**, e isso já é garantido e testado (`isolation_test.sql`). Esse teste será **ampliado** para cada tabela nova.

### 5.2 Entre módulos (segmento como barreira adicional)
- Políticas e funções do módulo exigem `store_has_module(store_id, 'service_orders')`. Um administrador de loja de roupas que chame uma função de OS recebe erro, mesmo sem dados para ver.
- Papéis: `admin` (tudo), `manager`, `staff` (atendimento), `technician` (diagnóstico e status das OS atribuídas; **sem** financeiro). A matriz é aplicada **no banco**, não só na interface.

### 5.3 Pontos de exposição pública (assistência)
Só **duas** funções liberadas a visitantes, ambas com limite de abuso (reuso de `rl_allow`):
1. `create_service_request(...)`: o cliente abre uma solicitação (nome, telefone, aparelho, problema). Entra com status inicial e `source = 'site'`; **não** expõe nada além de um código.
2. `track_service_order(token)`: consulta por **token longo e aleatório** (não por número sequencial), devolvendo o mínimo: status, modelo, previsão, eventos marcados como visíveis. **Nunca** telefone, documento ou valores internos.

### 5.4 Dados pessoais (LGPD)
- `customers`, IMEI e fotos são dados pessoais: acesso só pela equipe da empresa, trilha em `audit_log`, e plano de **exportação/anonimização por cliente**.
- **Não armazenar senha/padrão de desbloqueio do aparelho.** Se o negócio exigir, guardar apenas "informada: sim/não" ou usar criptografia com papel restrito e auditoria (decisão a tomar com cuidado).

### 5.5 Falha compartilhada
Um projeto único significa um domínio de falha único e **restauração de backup do banco inteiro** (não por empresa). Mitigação: função de **exportação por empresa** e, se um dia necessário, mover uma empresa para outro projeto (possível porque tudo é indexado por `store_id` UUID).

---

## 6. Evitar conflitos entre segmentos
1. **Migrações só aditivas** e numeradas; módulo novo = arquivo novo, sem editar o antigo.
2. **Nomes por domínio** (`service_*`, `devices`), sem sobrepor `orders`/`sales` do comércio.
3. **Funções com prefixo de módulo** e verificação de módulo no início (`require_module('service_orders')`).
4. **Alterações no núcleo** (ex.: `sales`) exigem a bateria de regressão dos **dois** segmentos antes do deploy.
5. Apps separados no front; banco comum **sem lógica de interface**.

## 7. Escalabilidade e novos segmentos
- **Índices** começando por `store_id` em toda tabela nova; consultas sempre filtradas por empresa (as políticas já usam `(select current_store_id())`, que o Postgres avalia uma vez por consulta).
- **Novo segmento em 5 passos:** (1) linha em `business_segments` + módulos padrão; (2) migração aditiva com as tabelas do módulo no molde do item 5.1; (3) funções/RLS com `require_module`; (4) testes de isolamento e de regressão; (5) novo app front em projeto Vercel próprio.
- **Futuro, quando houver necessidade:** uma pessoa em mais de uma empresa (hoje `profiles` é 1 usuário = 1 empresa) pede uma tabela `store_members` e "empresa ativa" no token; partições/réplicas de leitura; cotas por empresa. **Nada disso é necessário para a fase atual**, e o desenho proposto não impede.

---

## 8. Fluxo de status da OS (referência a validar com você)
```
  [Aguardando avaliação] ─> [Em análise técnica] ─> [Aguardando aprovação do orçamento]
                                      │                        │ aprovado            │ reprovado
                                      │                        v                     v
                                      │                [Aguardando peças]*      [Cancelado/Sem reparo]
                                      │                        │
                                      v                        v
                              [Em manutenção] <────────────────┘
                                      │
                                      v
                          [Serviço concluído] ─> [Entregue] (pagamento → venda/financeiro)
  * opcional: só se faltar peça.    "Cancelado" é possível em qualquer ponto antes de "Entregue".
```
Acréscimos sugeridos ao seu rascunho: **Orçamento reprovado / sem conserto** e **Retorno em garantia** (nova OS ligada à original). As transições válidas ficam numa função única do banco (`transition_service_order`), não espalhadas no front.
**Peças:** baixa do estoque ao entrar em manutenção (ou ao concluir; definir) e devolução se a OS for cancelada, sempre por `stock_movements`.

---

## 9. Plano de implementação (após sua aprovação)
Cada fase é **aditiva**, tem **backup antes**, **teste de regressão** e **rollback**, e declara o efeito sobre a loja de roupas.

| Fase | Conteúdo | Efeito na loja de roupas | Risco |
|---|---|---|---|
| 0 | Aprovação desta arquitetura; decisões da seção 10; baseline de testes (`isolation`, `check_*`, `security_*`) | nenhum | — |
| 1 | **Núcleo**: `business_segments`, `stores.segment` (backfill `apparel`), `store_modules`, `store_has_module`, `store_sequences`, `platform_create_store(segmento)` | nenhum | Baixo |
| 2 | **Clientes**: `customers`, `orders.customer_id` (opcional) e tela "Clientes" no painel | ganha cadastro de clientes (opcional) | Baixo |
| 3 | **Módulo OS (banco)**: tabelas, RLS, funções, auditoria, testes de isolamento e de módulo | nenhum | Baixo |
| 4 | **Integração financeira/estoque**: alteração 6 em `sales`, `service_use` em estoque, extensão de relatórios | só se mexer em `list_sales`; coberto por regressão | **Médio** |
| 5 | **App Assistência**: autenticação, painel de OS, abertura pública e acompanhamento, identidade visual própria | nenhum | Médio |
| 6 | **Endurecimento e entrega**: testes de segurança do módulo, LGPD, carga, manuais, deploy separado | nenhum | Baixo |

## 10. Decisões que preciso de você antes de implementar
1. **A assistência também vende produtos/acessórios** (vitrine pública, como a loja)? Define se usa `orders/sales` do comércio além da OS.
2. **Peças** controladas no estoque? Com **custo** (margem)? Baixa no início do reparo ou na conclusão?
3. **Cliente abre OS pelo site**: quais dados mínimos? Acompanhamento por **link com token** (recomendado) ou por código + telefone?
4. **Alteração 6 (`sales` aceitar OS)** ou alternativa conservadora (3.4)?
5. **Uma empresa = um local**, ou precisa de **filiais/unidades**?
6. **Pessoa em mais de uma empresa** (ex.: dono de uma loja e de uma assistência)? Hoje exigiria dois logins.
7. **Senha/padrão do aparelho**: não armazenar (recomendado) ou precisa guardar?
8. **Impressão** da OS (comprovante/termo de garantia em PDF) e **notificações** (WhatsApp manual ou integração)?
9. **Domínios:** subdomínio por app (ex.: `loja.…` e `assistencia.…`) ou domínios próprios por empresa?
10. Status: aprovar a lista da seção 8 (com os acréscimos) ou ajustar.

## 11. Conclusão
Reaproveitar o banco atual é **tecnicamente seguro e a abordagem profissional**: o isolamento por empresa já existe e é testado; o que a assistência precisa é um **cadastro de clientes**, um **módulo de OS** e uma **integração cuidadosa com estoque e financeiro**. O único ponto sensível é generalizar `sales`; todo o resto é aditivo e não altera o comportamento da loja de roupas. **Nada será implementado até a sua aprovação.**
