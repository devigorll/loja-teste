import { redirect } from "next/navigation";
import { SETTINGS_SECTIONS, settingsHref } from "@/lib/admin/settings";

export default function SettingsIndex() {
  redirect(settingsHref(SETTINGS_SECTIONS[0].slug));
}
