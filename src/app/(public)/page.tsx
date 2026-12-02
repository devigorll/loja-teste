import Image from "next/image";
import Link from "next/link";
import { ArrowRight, MessageCircle, Store as StoreIcon, Truck } from "lucide-react";
import { ProductCard } from "@/components/shop/product-card";
import { Reveal } from "@/components/shop/reveal";
import { Hero } from "@/components/shop/hero";
import { Carousel } from "@/components/shop/carousel";
import { getCategories, getProducts, getStore, mainImage, type Product } from "@/lib/catalog";
import { DEFAULT_CATEGORY_IMAGE } from "@/lib/defaults";
import { isValidImageUrl, pickHeroImage, type HeroCandidate } from "@/lib/hero-image";

// A loja é resolvida pelo domínio (headers), então a página já é gerada a cada acesso. Declarar isso evita que
// um cache futuro congele o sorteio da imagem principal e as imagens de categoria editadas no painel.
export const dynamic = "force-dynamic";

const HEADLINE = "Roupa para quem não espera a cidade acordar.";

export default async function HomePage() {
  const [store, categories, products] = await Promise.all([getStore(), getCategories(), getProducts()]);
  const available = products.filter((p) => p.product_variants.some((v) => v.stock > 0));
  const featured = products.filter((p) => p.is_featured).slice(0, 8);
  const news = products.slice(0, 8);
  const spotlight = news[0];

  // Imagem principal: sorteada a cada carregamento entre as fotos reais dos produtos com estoque (sem consulta extra).
  // Sem produtos/fotos válidas, o Hero usa a imagem padrão.
  const pool: HeroCandidate[] = available.flatMap((p) => {
    const url = mainImage(p);
    return isValidImageUrl(url) ? [{ url, alt: p.name, slug: p.slug }] : [];
  });
  const hero = pickHeroImage(pool);

  // Imagem de cada categoria = a escolhida no painel (Configurações > Personalização). Sem ela, a imagem padrão.
  const tiles = categories.map((c) => ({ ...c, image: isValidImageUrl(c.image_url) ? c.image_url : DEFAULT_CATEGORY_IMAGE }));
  const marquee = [store.name, ...categories.map((c) => c.name)];

  const info = [
    store.delivery_info && { icon: Truck, title: "Entrega", text: store.delivery_info },
    store.pickup_info && { icon: StoreIcon, title: "Retirada", text: store.pickup_info },
    store.whatsapp && { icon: MessageCircle, title: "Atendimento", text: "Tire dúvidas e combine seu pedido direto pelo WhatsApp." },
  ].filter(Boolean) as { icon: typeof Truck; title: string; text: string }[];

  return (
    <>
      <Hero headline={HEADLINE} description={store.description} image={hero?.url ?? null} imageAlt={hero?.alt ?? ""} href={hero ? `/produto/${hero.slug}` : null} />

      {/* Faixa em movimento com as categorias (CSS puro, sem custo de JavaScript) */}
      <div className="sh-marquee overflow-hidden border-y border-line py-4" aria-hidden="true">
        <div className="sh-marquee-track">
          {[0, 1].map((k) => (
            <div key={k} className="flex shrink-0 items-center">
              {marquee.map((t, i) => (
                <span key={`${k}-${i}`} className="sh-display flex items-center text-3xl sm:text-4xl">
                  <span className="px-6">{t}</span><span className="text-muted">/</span>
                </span>
              ))}
            </div>
          ))}
        </div>
      </div>

      {tiles.length > 0 && (
        <section className="sh-wrap pt-16 sm:pt-24" aria-label="Categorias">
          <Reveal className="mb-6 flex items-end justify-between gap-4 sm:mb-8">
            <h2 className="sh-display text-4xl sm:text-6xl">Compre por categoria</h2>
          </Reveal>
          <div className="sh-hide-scroll -mx-4 flex snap-x snap-mandatory gap-3 overflow-x-auto px-4 sm:mx-0 sm:grid sm:grid-cols-2 sm:gap-4 sm:overflow-visible sm:px-0 lg:grid-cols-4">
            {tiles.map((c, i) => (
              <Reveal key={c.id} delay={(i % 4) * 0.07} className="w-[68%] shrink-0 snap-start sm:w-auto">
                <Link href={`/catalogo?categoria=${c.slug}`} className="group sh-media block aspect-[4/5]">
                  <Image src={c.image} alt="" fill unoptimized={c.image.endsWith(".svg")} sizes="(min-width:1024px) 25vw, (min-width:640px) 50vw, 68vw" className="object-cover transition-transform duration-700 ease-brand group-hover:scale-[1.06]" />
                  <span className="absolute inset-0 bg-gradient-to-t from-black/70 via-black/10 to-transparent" />
                  <span className="absolute inset-x-0 bottom-0 flex items-end justify-between p-4 text-white sm:p-5">
                    <span className="sh-display text-3xl sm:text-4xl">{c.name}</span>
                    <ArrowRight size={22} className="mb-1 -translate-x-2 opacity-0 transition duration-300 group-hover:translate-x-0 group-hover:opacity-100 max-sm:translate-x-0 max-sm:opacity-100" />
                  </span>
                </Link>
              </Reveal>
            ))}
          </div>
        </section>
      )}

      {featured.length > 0 && (
        <section className="sh-wrap pt-16 sm:pt-24" aria-label="Em destaque">
          <Reveal className="mb-6 flex items-end justify-between gap-4">
            <h2 className="sh-display text-4xl sm:text-6xl">Em destaque</h2>
            <Link href="/catalogo" className="sh-link shrink-0 text-sm font-semibold">Ver tudo</Link>
          </Reveal>
          <Carousel label="Produtos em destaque">
            {featured.map((p, i) => (
              <div key={p.id} className="w-[62%] shrink-0 snap-start sm:w-[calc((100%-2rem)/3)] lg:w-[calc((100%-3rem)/4)]">
                <ProductCard product={p} priority={i < 2} />
              </div>
            ))}
          </Carousel>
        </section>
      )}

      {/* Faixa editorial invertida em relação ao tema */}
      {spotlight && (
        <section className="sh-invert mt-16 sm:mt-24" aria-label="Destaque">
          <div className="sh-wrap grid items-center gap-8 py-12 sm:py-16 lg:grid-cols-2 lg:gap-16">
            <Reveal>
              <p className="sh-eyebrow mb-4">Acabou de chegar</p>
              <h2 className="sh-display text-5xl sm:text-7xl lg:text-8xl">{spotlight.name}</h2>
              {spotlight.description && <p className="mt-5 line-clamp-3 max-w-md text-muted">{spotlight.description}</p>}
              <Link href={`/produto/${spotlight.slug}`} className="sh-btn sh-btn-primary group mt-8">Conhecer <ArrowRight size={18} className="transition-transform duration-300 group-hover:translate-x-1" /></Link>
            </Reveal>
            <Reveal delay={0.1}>
              <Link href={`/produto/${spotlight.slug}`} className="sh-media group block aspect-[5/4]">
                {mainImage(spotlight) && <Image src={mainImage(spotlight)!} alt={spotlight.name} fill unoptimized={mainImage(spotlight)!.endsWith(".svg")} sizes="(min-width:1024px) 45vw, 100vw" className="object-cover transition-transform duration-700 ease-brand group-hover:scale-[1.04]" />}
              </Link>
            </Reveal>
          </div>
        </section>
      )}

      <Grid title="Novidades" href="/catalogo?ordem=novidades" items={news} />

      {info.length > 0 && (
        <section className="sh-wrap pt-16 sm:pt-24" aria-label="Informações da loja">
          <div className="grid gap-px overflow-hidden border border-line bg-line md:grid-cols-3">
            {info.map((it, i) => (
              <Reveal key={it.title} delay={i * 0.08} className="bg-surface p-6 sm:p-8">
                <it.icon size={26} strokeWidth={1.6} />
                <h3 className="sh-display mt-4 text-2xl">{it.title}</h3>
                <p className="mt-2 text-sm text-muted">{it.text}</p>
              </Reveal>
            ))}
          </div>
        </section>
      )}
    </>
  );
}

function Grid({ title, href, items }: { title: string; href: string; items: Product[] }) {
  if (items.length === 0) return null;
  return (
    <section className="sh-wrap pt-16 sm:pt-24" aria-label={title}>
      <Reveal className="mb-6 flex items-end justify-between gap-4 sm:mb-8">
        <h2 className="sh-display text-4xl sm:text-6xl">{title}</h2>
        <Link href={href} className="sh-link shrink-0 text-sm font-semibold">Ver tudo</Link>
      </Reveal>
      <div className="grid grid-cols-2 gap-x-3 gap-y-8 sm:gap-x-4 lg:grid-cols-4">
        {items.map((p, i) => <Reveal key={p.id} delay={(i % 4) * 0.06} y={18}><ProductCard product={p} /></Reveal>)}
      </div>
    </section>
  );
}
