import type { ReactNode } from "react";
import { PageHeader } from "@/components/admin/page-header";
import { SettingsNav } from "@/components/admin/settings-nav";

export default function SettingsLayout({ children }: { children: ReactNode }) {
  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <PageHeader title="Configurações" subtitle="Personalize a loja e gerencie a segurança do painel." />
      <SettingsNav />
      {children}
    </div>
  );
}
