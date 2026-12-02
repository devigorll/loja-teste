# Estoque por variações (v0.10)

## Como funciona
- Produto **simples**: sem opções, um único campo de estoque.
- Produto **com variações**: o administrador cria até 3 **opções** (Cor, Tamanho, Modelo, Material… livres) e seus **valores**. O sistema gera as combinações; cada uma tem estoque, status e ativação próprios.
- Edição numa única tela (`/admin/estoque/[id]`): planilha (tabela no computador, cartões no celular), edição em massa (seleciona por valor, define/soma/subtrai, ativa/desativa, exclui) e **revisão das alterações antes de gravar**.
- O estoque total do produto é sempre a soma das variações ativas.

## Banco (migração `0013_variant_options.sql`)
| Item | Para quê |
|---|---|
| `products.option_names` | nomes das opções, em ordem (vazio = produto simples) |
| `product_variants.options` / `label` / `option_key` | valores da combinação, rótulo ("Preto / P") e chave única (gatilho `variant_compute`) |
| `product_variants.size` / `color` | espelhos das opções "Tamanho" e "Cor": loja e filtros seguem funcionando |
| `order_items.variant_label` | rótulo gravado no pedido (histórico independe do cadastro atual) |
| `unique (product_id, option_key)` | impede combinações duplicadas (sem diferenciar maiúsculas) |
| `admin_save_product` | salva produto + opções + variações + estoque **numa transação**; recusa se o estoque mudou desde que a tela abriu (`expected_stock`) |
| `restock_sale` | devolve ao estoque os itens de uma venda totalmente estornada (opcional, uma vez, com código) |

Produtos existentes são convertidos sozinhos para as opções **Cor** e **Tamanho**; estoque, vendas e histórico não são alterados.

## Regras de estoque (já existentes, preservadas)
- Pedido da loja **não** baixa estoque (é uma "possível venda"). A baixa acontece na **confirmação da venda**, por variação (`confirm_sale`).
- Cancelar só vale antes da confirmação, então nunca há estoque a devolver.
- **Estornos são financeiros** (por valor). Para a mercadoria voltar ao estoque, use "Devolver itens ao estoque" na venda estornada.
- Variação **excluída** só se nunca apareceu em pedido/venda; senão, **desative**.

## Aplicar e testar
1. Faça backup, rode `supabase/migrations/0013_variant_options.sql` (SQL Editor).
2. Rode `supabase/tests/check_variants.sql` (informe um UUID de usuário; opcionalmente o código para testar estorno). Deve terminar com `RESULTADO: TUDO OK` (o teste desfaz tudo).
3. Publique o front e confira um produto antigo, um novo e um simples.
