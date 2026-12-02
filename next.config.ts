import type { NextConfig } from "next";

const supabaseHost = process.env.NEXT_PUBLIC_SUPABASE_URL
  ? new URL(process.env.NEXT_PUBLIC_SUPABASE_URL).hostname
  : undefined;

const nextConfig: NextConfig = {
  eslint: { ignoreDuringBuilds: true },
  // O Controle de caixa foi incorporado ao Dashboard: favoritos antigos continuam funcionando.
  async redirects() {
    return [
      { source: "/admin/caixa", destination: "/admin", permanent: true },
      // A aba Segurança agora é uma seção de Configurações
      { source: "/admin/seguranca", destination: "/admin/configuracoes/seguranca", permanent: true },
    ];
  },
  images: {
    remotePatterns: supabaseHost ? [{ protocol: "https", hostname: supabaseHost }] : [],
    formats: ["image/avif", "image/webp"],
  },
};
export default nextConfig;
