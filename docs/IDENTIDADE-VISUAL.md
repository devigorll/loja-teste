# Identidade visual — Vértice

Monocromática (preto, branco e cinzas) em toda a plataforma. Loja = experiência comercial e editorial; painel = funcional e discreto. Os dois compartilham **os mesmos tokens** (`src/app/globals.css`).

## Onde mudar
| Quero mudar… | Edite |
|---|---|
| Cores da loja (claro/escuro) | `.sh` e `.dark .sh` em `globals.css` |
| Cores do painel | `:root` e `.dark` em `globals.css` |
| Seção sempre escura / invertida | `.sh-dark`, `.sh-invert` |
| Raio dos campos, curva de movimento | `--r-field`, `--ease` (`.sh`) e `--ease-brand` (`@theme`) |
| Símbolo da marca | `components/brand/brand-mark.tsx` (usado na loja e no painel) |
| Fonte | `src/app/layout.tsx` (Archivo) |

## Padrões
- **Títulos**: `.sh-display` (Archivo condensada, peso 900, caixa alta). **Rótulos**: `.sh-eyebrow`. **Texto**: Archivo normal.
- **Botões** (pílula): `.sh-btn` + `.sh-btn-primary` / `.sh-btn-outline` (+ `.sh-btn-block`). **Ícones**: `lucide-react`, traço fino; botão de ícone `.sh-icon-btn`.
- **Campos**: `.sh-field`. **Chips/seleção**: `.sh-chip` (`aria-pressed`). **Link**: `.sh-link`.
- **Cartões/imagens**: cantos retos (`.sh-media`). **Container**: `.sh-wrap`.
- **Estados** (sucesso/alerta/erro) sem cores novas: peso, contorno e ícone.
- **Movimento**: uma curva só; 200–350 ms em interações, 500–800 ms em entradas; só `transform`/`opacity`. Respeita "reduzir movimento".
- Na loja use `m.*` (framer-motion com `LazyMotion`), nunca `motion.*`.
