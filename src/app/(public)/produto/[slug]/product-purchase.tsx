"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { Check, Minus, Plus } from "lucide-react";
import { AnimatePresence, m } from "framer-motion";
import type { Product } from "@/lib/catalog";
import { formatBRL } from "@/lib/format";
import { useCart } from "@/lib/store/cart";
import { useShopUI } from "@/lib/store/ui";

export function ProductPurchase({ product, image }: { product: Product; image: string | null }) {
  const variants = product.product_variants;
  const sizes = useMemo(() => [...new Set(variants.map((v) => v.size))], [variants]);
  const colors = useMemo(() => {
    const map = new Map<string, string | null>();
    variants.forEach((v) => map.set(v.color, v.color_hex));
    return [...map];
  }, [variants]);

  const firstAvail = variants.find((v) => v.stock > 0);
  const [size, setSize] = useState(firstAvail?.size ?? sizes[0]);
  const [color, setColor] = useState(firstAvail?.color ?? colors[0]?.[0]);
  const [qty, setQty] = useState(1);
  const [added, setAdded] = useState(false);
  const [stuck, setStuck] = useState(false); // barra fixa de compra no celular
  const add = useCart((s) => s.add);
  const openCart = useShopUI((s) => s.openCart);
  const ctaRef = useRef<HTMLDivElement>(null);

  const variant = variants.find((v) => v.size === size && v.color === color);
  const stock = variant?.stock ?? 0;
  const soldOut = variants.every((v) => v.stock === 0);
  const unit = variant?.price_override ?? product.promo_price ?? product.price;
  const available = (s: string, c: string) => (variants.find((v) => v.size === s && v.color === c)?.stock ?? 0) > 0;

  useEffect(() => {
    const el = ctaRef.current;
    if (!el) return;
    const io = new IntersectionObserver(([e]) => setStuck(!e.isIntersecting && e.boundingClientRect.top < 0), { threshold: 0 });
    io.observe(el);
    return () => io.disconnect();
  }, [soldOut]);

  function handleAdd() {
    if (!variant || stock === 0) return;
    add({ variantId: variant.id, slug: product.slug, name: product.name, size, color, price: unit, qty, max: stock, image });
    setAdded(true);
    openCart(); // mostra a sacola com o item recém-adicionado
    setTimeout(() => setAdded(false), 1600);
  }

  if (soldOut) {
    return <p className="border border-line bg-surface-2 p-5 font-medium">Produto esgotado. Em breve teremos reposição!</p>;
  }

  const cta = (
    <AnimatePresence mode="wait" initial={false}>
      <m.span key={added ? "ok" : "add"} initial={{ y: 14, opacity: 0 }} animate={{ y: 0, opacity: 1 }} exit={{ y: -14, opacity: 0 }} transition={{ duration: 0.2 }} className="flex items-center justify-center gap-2">
        {added ? <><Check size={18} /> Adicionado</> : "Adicionar à sacola"}
      </m.span>
    </AnimatePresence>
  );

  return (
    <div className="space-y-7">
      <p className="flex items-baseline gap-3 text-2xl font-bold">
        {formatBRL(unit)}
        {!variant?.price_override && product.promo_price && <span className="text-base font-normal text-muted line-through">{formatBRL(product.price)}</span>}
      </p>

      <fieldset>
        <legend className="mb-3 text-sm font-semibold">Cor <span className="font-normal text-muted">· {color}</span></legend>
        <div className="flex flex-wrap gap-3">
          {colors.map(([name, hex]) => {
            const ok = sizes.some((s) => available(s, name));
            return (
              <button key={name} type="button" disabled={!ok} aria-label={`${name}${ok ? "" : " (esgotada)"}`} aria-pressed={color === name}
                onClick={() => { setColor(name); setQty(1); if (!available(size, name)) setSize(sizes.find((s) => available(s, name)) ?? size); }}
                style={{ backgroundColor: hex ?? "#cccccc" }}
                className={`size-10 rounded-full border border-line transition active:scale-90 disabled:opacity-30 ${color === name ? "ring-2 ring-ink ring-offset-2 ring-offset-app" : "hover:scale-110"}`} />
            );
          })}
        </div>
      </fieldset>

      <fieldset>
        <legend className="mb-3 text-sm font-semibold">Tamanho</legend>
        <div className="grid grid-cols-4 gap-2">
          {sizes.map((s) => {
            const ok = color ? available(s, color) : false;
            return (
              <button key={s} type="button" disabled={!ok} aria-pressed={size === s} onClick={() => { setSize(s); setQty(1); }}
                className="sh-chip !rounded-lg !min-h-12">
                {s}
              </button>
            );
          })}
        </div>
      </fieldset>

      <p className="text-sm text-muted" aria-live="polite">
        {stock === 0 ? "Esta combinação está esgotada." : stock <= 3 ? `Restam apenas ${stock} unidades.` : `${stock} unidades disponíveis.`}
      </p>

      <div ref={ctaRef} className="flex items-center gap-3">
        <div className="flex items-center rounded-full border border-line">
          <button type="button" aria-label="Diminuir quantidade" disabled={qty <= 1} onClick={() => setQty(qty - 1)} className="grid size-12 place-items-center transition active:scale-90 disabled:opacity-30"><Minus size={16} /></button>
          <span className="w-8 text-center font-semibold" aria-live="polite">{qty}</span>
          <button type="button" aria-label="Aumentar quantidade" disabled={qty >= stock} onClick={() => setQty(qty + 1)} className="grid size-12 place-items-center transition active:scale-90 disabled:opacity-30"><Plus size={16} /></button>
        </div>
        <button type="button" onClick={handleAdd} disabled={stock === 0} className="sh-btn sh-btn-primary !min-h-12 flex-1 overflow-hidden">{cta}</button>
      </div>

      {/* Celular: barra de compra fixa quando o botão principal sai da tela */}
      <AnimatePresence>
        {stuck && (
          <m.div initial={{ y: "100%" }} animate={{ y: 0 }} exit={{ y: "100%" }} transition={{ duration: 0.3, ease: [0.22, 1, 0.36, 1] }}
            className="fixed inset-x-0 bottom-0 z-30 flex items-center gap-4 border-t border-line bg-surface/95 px-4 pb-[max(0.75rem,env(safe-area-inset-bottom))] pt-3 backdrop-blur lg:hidden">
            <div className="min-w-0">
              <p className="truncate text-sm font-semibold">{product.name}</p>
              <p className="text-sm text-muted">{formatBRL(unit)} · {size} · {color}</p>
            </div>
            <button type="button" onClick={handleAdd} disabled={stock === 0} className="sh-btn sh-btn-primary ml-auto shrink-0">Adicionar</button>
          </m.div>
        )}
      </AnimatePresence>
    </div>
  );
}
