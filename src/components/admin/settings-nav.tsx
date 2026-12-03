"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { SETTINGS_SECTIONS, settingsHref, type SettingsSlug } from "@/lib/admin/settings";

/** Abas das seções de Configurações (rolam na horizontal em telas pequenas). */
export function SettingsNav({ isAdmin }: { isAdmin: boolean }) {
  const path = usePathname();
  return (
    <nav aria-label="Seções de configurações" className="-mx-4 overflow-x-auto px-4 [scrollbar-width:none] sm:mx-0 sm:px-0 [&::-webkit-scrollbar]:hidden">
      <ul className="flex w-max gap-2 border-b border-line pb-3 sm:w-auto">
        {SETTINGS_SECTIONS.filter((s) => isAdmin || !s.adminOnly).map((s) => {
          const active = path.startsWith(settingsHref(s.slug as SettingsSlug));
          return (
            <li key={s.slug}>
              <Link href={settingsHref(s.slug as SettingsSlug)} aria-current={active ? "page" : undefined}
                className={`flex min-h-11 items-center whitespace-nowrap rounded-full px-4 text-sm font-semibold transition ${active ? "bg-accent text-accent-ink" : "text-muted hover:bg-surface-2 hover:text-ink"}`}>
                {s.label}
              </Link>
            </li>
          );
        })}
      </ul>
    </nav>
  );
}
