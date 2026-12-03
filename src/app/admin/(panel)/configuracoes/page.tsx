import { redirect } from "next/navigation";
import { requireStaff } from "@/lib/auth/require-staff";
import { SETTINGS_SECTIONS, settingsHref } from "@/lib/admin/settings";

export default async function SettingsIndex() {
  await requireStaff();
  redirect(settingsHref(SETTINGS_SECTIONS[0].slug));
}
