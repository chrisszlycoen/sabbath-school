"use client";

import { Download, CheckCircle2 } from "lucide-react";
import { useEffect, useState } from "react";
import { useI18n } from "@/lib/i18n/client";
import { clearInstallPrompt, getInstallPrompt, type InstallEvent } from "./app-runtime";

export function InstallApp() {
  const { t } = useI18n();
  const [prompt, setPrompt] = useState<InstallEvent | null>(null);
  const [installed, setInstalled] = useState(false);
  useEffect(() => {
    const media = window.matchMedia("(display-mode: standalone)");
    const update = () => setInstalled(media.matches || Boolean((navigator as Navigator & { standalone?: boolean }).standalone));
    update();
    const onPrompt = () => setPrompt(getInstallPrompt());
    onPrompt();
    const onInstalled = () => { setInstalled(true); setPrompt(null); clearInstallPrompt(); };
    window.addEventListener("rca-sda:install-prompt", onPrompt);
    window.addEventListener("appinstalled", onInstalled);
    media.addEventListener("change", update);
    return () => {
      window.removeEventListener("rca-sda:install-prompt", onPrompt);
      window.removeEventListener("appinstalled", onInstalled);
      media.removeEventListener("change", update);
    };
  }, []);
  return <section className="settings-section">
    <div className="section-icon"><Download size={22} aria-hidden /></div>
    <h2>{t("Install the app")}</h2><p>{t("Add RCA SDA to your home screen for easy access.")}</p>
    {installed ? <p className="mt-4 flex items-center gap-2"><CheckCircle2 size={20} aria-hidden />{t("Already installed")}</p> : prompt ? <button type="button" className="btn btn-primary mt-4" onClick={async () => {
      await prompt.prompt();
      await prompt.userChoice;
      setPrompt(null);
      clearInstallPrompt();
    }}>{t("Install")}</button> : <p className="install-help">{t("In Safari, tap Share, then Add to Home Screen. In Chrome, open the menu and choose Install app or Add to home screen.")}</p>}
  </section>;
}
