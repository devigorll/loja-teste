"use client";

import Image from "next/image";
import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { ArrowRight } from "lucide-react";
import { m, useScroll, useTransform } from "framer-motion";
import { DEFAULT_HERO_IMAGE } from "@/lib/defaults";

const EASE = [0.22, 1, 0.36, 1] as const;

/** Abertura da loja: título gigante, imagem de um produto real e leve parallax ao rolar. */
export function Hero({ headline, description, image, imageAlt, href }: { headline: string; description: string | null; image: string | null; imageAlt: string; href?: string | null }) {
  const ref = useRef<HTMLElement>(null);
  // Foto sorteada no servidor. Se ela falhar ao carregar (arquivo removido, rede), cai na imagem padrão em vez de ficar um buraco.
  const [failed, setFailed] = useState(false);
  useEffect(() => setFailed(false), [image]);
  const src = !image || failed ? DEFAULT_HERO_IMAGE : image;
  const isDefault = src === DEFAULT_HERO_IMAGE;
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end start"] });
  const imgY = useTransform(scrollYProgress, [0, 1], ["0%", "12%"]);
  const textY = useTransform(scrollYProgress, [0, 1], ["0%", "-8%"]);
  const fade = useTransform(scrollYProgress, [0, 0.8], [1, 0.2]);

  return (
    <section ref={ref} className="sh-dark relative overflow-hidden">
      <div className="sh-wrap grid min-h-[calc(100dvh-6rem)] items-end gap-8 pb-10 pt-16 sm:pb-14 lg:grid-cols-12 lg:gap-6">
        <m.div style={{ y: textY, opacity: fade }} className="lg:col-span-7">
          <m.p initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: 0.1, duration: 0.6 }} className="sh-eyebrow mb-5">Nova coleção</m.p>
          <h1 className="sh-display text-[clamp(3rem,11.5vw,9.5rem)]">
            {headline.split(" ").map((w, i) => (
              <span key={i} className="mr-[0.22em] -my-[0.1em] inline-block overflow-hidden py-[0.1em] align-bottom">
                <m.span className="inline-block" initial={{ y: "110%" }} animate={{ y: 0 }} transition={{ duration: 0.8, delay: 0.15 + i * 0.05, ease: EASE }}>{w}</m.span>
              </span>
            ))}
          </h1>
          {description && <m.p initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: 0.7, duration: 0.6 }} className="mt-6 max-w-md text-muted">{description}</m.p>}
          <m.div initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: 0.85, duration: 0.6 }} className="mt-8 flex flex-wrap gap-3">
            <Link href="/catalogo?ordem=novidades" className="sh-btn sh-btn-primary group">Ver novidades <ArrowRight size={18} className="transition-transform duration-300 group-hover:translate-x-1" /></Link>
            <Link href="/catalogo" className="sh-btn sh-btn-outline">Todo o catálogo</Link>
          </m.div>
        </m.div>

        <m.div style={{ y: imgY }} initial={{ opacity: 0, scale: 0.96 }} animate={{ opacity: 1, scale: 1 }} transition={{ duration: 1, delay: 0.3, ease: EASE }} className="hidden lg:col-span-5 lg:block">
          {(() => {
            const media = (
              <div className="sh-media group aspect-[4/5]">
                <Image src={src} alt={isDefault ? "" : imageAlt} fill priority unoptimized={src.endsWith(".svg")} sizes="40vw" onError={() => setFailed(true)}
                  className="object-cover transition-transform duration-700 ease-brand group-hover:scale-[1.03]" />
              </div>
            );
            return href && !isDefault ? <Link href={href} aria-label={`Ver ${imageAlt}`}>{media}</Link> : media;
          })()}
        </m.div>
      </div>
    </section>
  );
}
