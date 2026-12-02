/** Símbolo da marca: um vértice (triângulo). Usa a cor do texto, então funciona em qualquer fundo. */
export function BrandMark({ size = 18, className = "" }: { size?: number; className?: string }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" className={className}>
      <path d="M12 2.5 23 21.5H1z" />
    </svg>
  );
}
