# Personalização da loja (v0.11)

## Imagem principal da página inicial
- Sorteada **no servidor a cada carregamento** entre as fotos reais (principal) dos produtos **com estoque**. Nenhuma imagem extra a cadastrar e nenhuma consulta nova (usa a lista de produtos que a página já carrega).
- A imagem sorteada é pré-carregada (`priority`): sem "piscar" e sem atrasar a página. Ela leva ao produto.
- **Fallback:** sem produtos/fotos válidas (ou se a foto falhar ao carregar) mostra `public/defaults/hero-default.svg`.
- A página declara `dynamic = "force-dynamic"` (a loja já é resolvida por domínio): garante que nenhum cache futuro congele o sorteio.

## Imagens das categorias
- Painel: **Configurações → Personalização da loja**. Lista todas as categorias (inclusive as ocultas), com prévia no formato do card da loja, troca de imagem com **prévia antes de salvar**, e "Voltar ao padrão".
- Banco: coluna `categories.image_url` (migração `0014_category_images.sql`). Arquivos em `media/<loja>/categories/<categoria>/` (mesmo bucket, limite de 5 MB e tipos do upload de produtos). Independente das fotos de produtos.
- A loja lê `image_url` a cada acesso: após salvar, a nova imagem aparece no próximo carregamento. A imagem anterior é apagada do Storage (melhor esforço). Sem imagem personalizada → `public/defaults/category-default.svg`.
- Se o deploy do código ocorrer antes da migração, as categorias continuam aparecendo (sem imagem personalizada).

## Configurações (aba antes chamada "Segurança")
- `/admin/configuracoes` → seções em abas: **Personalização da loja** e **Segurança** (PIN, sem alterações).
- `/admin/seguranca` redireciona para `/admin/configuracoes/seguranca`.
- **Nova configuração no futuro:** 1) adicionar um item em `src/lib/admin/settings.ts`; 2) criar `configuracoes/<slug>/page.tsx` com `<SettingsSection slug="...">`. Abas e títulos se atualizam sozinhos.

## Aplicar e testar
1. Rode `supabase/migrations/0014_category_images.sql`.
2. (Opcional) `supabase/tests/check_category_images.sql` (informe um UUID de usuário; termina com `RESULTADO: TUDO OK`).
3. Publique o front. No painel: Configurações → Personalização → escolha uma imagem, confira a prévia, salve e abra a loja.
