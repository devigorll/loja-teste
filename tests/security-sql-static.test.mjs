// Verificações ESTÁTICAS do SQL (não substituem rodar supabase/tests/*.sql no banco real).
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const sql = (f) => readFileSync(new URL(`../supabase/${f}`, import.meta.url), "utf8").replace(/\r\n/g, "\n");
const m15 = sql("migrations/0015_security_hardening.sql");

test("0015: visitante (anon) só lê as 5 tabelas do catálogo público", () => {
  assert.match(m15, /revoke all on all tables\s+in schema public from anon/);
  const grants = [...m15.matchAll(/grant select on ([^;]+?) to anon;/g)].map((x) => x[1].replace(/public\./g, "").split(",").map((s) => s.trim()).sort());
  assert.equal(grants.length, 1);
  assert.deepEqual(grants[0], ["categories", "product_images", "product_variants", "products", "store_settings"]);
  assert.ok(!/grant (insert|update|delete|all)[^;]* to anon/i.test(m15.replace(/revoke[^;]*;/gi, "")), "anon nunca recebe escrita");
});

test("0015: produtos e variações não aceitam mais escrita direta; só leitura para a equipe", () => {
  assert.match(m15, /revoke insert, update, delete on\s+public\.products, public\.product_variants, public\.profiles/);
  assert.match(m15, /drop policy if exists tenant_staff_products\s+on public\.products/);
  assert.match(m15, /create policy tenant_staff_read_products on public\.products for select to authenticated/);
  assert.ok(!/create policy \w+ on public\.(products|product_variants|profiles)[^;]*for (all|insert|update|delete)/i.test(m15));
});

test("0015: categorias só permitem trocar a imagem", () => {
  assert.match(m15, /grant update \(image_url\) on public\.categories to authenticated/);
});

test("0015: pedido público tem limite por loja e por origem", () => {
  const fn = m15.slice(m15.indexOf("create or replace function public.create_order"));
  assert.match(fn, /rl_allow\('order:store:'/);
  assert.match(fn, /rl_allow\('order:ip:'/);
  assert.match(fn, /revoke all on function public\.create_order\(uuid, text, text, text, jsonb, uuid\) from public/);
});

test("0015: auditoria é somente leitura para administradores e nunca guarda o hash do código", () => {
  assert.match(m15, /create policy admin_read_audit on public\.audit_log for select to authenticated\s+using \(store_id = \(select public\.current_store_id\(\)\) and \(select public\.is_admin\(\)\)\)/);
  assert.match(m15, /revoke all on public\.audit_log from anon, authenticated;\s+grant select on public\.audit_log to authenticated;/);
  assert.match(m15, /v_skip text\[\] := array\[[^\]]*'pin_hash'/);
});

test("0015: funções SECURITY DEFINER novas fixam search_path e revogam acesso público", () => {
  for (const name of ["rl_allow", "audit_row_change", "create_order"]) {
    const i = m15.indexOf(`function public.${name}(`);
    assert.ok(i > 0, name);
    const head = m15.slice(i, i + 400);
    assert.match(head, /security definer set search_path = public/, name);
    assert.match(m15, new RegExp(`revoke all on function public\\.${name}\\(`), name);
  }
});

test("rollback existe e restaura as políticas antigas", () => {
  const r = sql("rollback/0015_rollback.sql");
  for (const p of ["tenant_staff_products", "tenant_staff_product_variants", "tenant_staff_categories", "admin_manage_store_profiles"]) assert.ok(r.includes(`create policy ${p}`), p);
});

test("nenhuma migração concede privilégios de superusuário nem usa service_role", () => {
  for (const f of ["0013_variant_options.sql", "0014_category_images.sql", "0015_security_hardening.sql"]) {
    const t = sql(`migrations/${f}`);
    assert.ok(!/service_role|superuser|bypassrls/i.test(t), f);
  }
});
