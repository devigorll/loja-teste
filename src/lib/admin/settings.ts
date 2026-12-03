/**
 * Seções da página Configurações. Para ADICIONAR uma configuração nova:
 *  1) acrescente um item aqui; 2) crie a página em app/admin/(panel)/configuracoes/<slug>/page.tsx
 *  usando <SettingsSection slug="<slug>">. O menu de abas e os links se atualizam sozinhos.
 */
export const SETTINGS_SECTIONS: readonly { slug: string; label: string; description: string; adminOnly?: boolean }[] = [
  {
    slug: "personalizacao",
    label: "Personalização da loja",
    description: "Controle o que seus clientes veem na página inicial, sem mexer no código.",
  },
  {
    slug: "seguranca",
    label: "Segurança",
    description: "O código de 4 dígitos autoriza alterações em pedidos e a confirmação de pedidos editados. Ele é guardado criptografado e conferido pelo banco de dados. Após 5 erros seguidos, fica bloqueado por 15 minutos.",
  },
  {
    slug: "auditoria",
    label: "Auditoria",
    description: "Histórico de quem criou, alterou ou excluiu produtos, variações, categorias, formas de pagamento, usuários e configurações. Só administradores veem esta tela.",
    adminOnly: true,
  },
];

export type SettingsSlug = "personalizacao" | "seguranca" | "auditoria";
export const settingsHref = (slug: string) => `/admin/configuracoes/${slug}`;
