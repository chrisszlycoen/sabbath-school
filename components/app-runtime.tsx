"use client";

import { useEffect, useState } from "react";
import { WifiOff } from "lucide-react";
import { useI18n } from "@/lib/i18n/client";

export interface InstallEvent extends Event {
  prompt(): Promise<void>;
  userChoice: Promise<{ outcome: "accepted" | "dismissed" }>;
}
let installPrompt: InstallEvent | null = null;
export const getInstallPrompt = () => installPrompt;
export const clearInstallPrompt = () => { installPrompt = null; };

export function AppRuntime() {
  const [offline, setOffline] = useState(false);
  const { t } = useI18n();
  useEffect(() => {
    const update = () => setOffline(!navigator.onLine);
    update();
    window.addEventListener("online", update);
    window.addEventListener("offline", update);
    const onInstallPrompt = (event: Event) => {
      event.preventDefault();
      installPrompt = event as InstallEvent;
      window.dispatchEvent(new Event("rca-sda:install-prompt"));
    };
    window.addEventListener("beforeinstallprompt", onInstallPrompt);
    if ("serviceWorker" in navigator && process.env.NODE_ENV === "production") {
      navigator.serviceWorker.register("/sw.js").catch(() => { /* Reading still works if installation is unavailable. */ });
    }
    return () => {
      window.removeEventListener("online", update);
      window.removeEventListener("offline", update);
      window.removeEventListener("beforeinstallprompt", onInstallPrompt);
    };
  }, []);
  return offline ? <div className="connection-banner" role="status"><WifiOff size={18} aria-hidden />{t("You’re offline. Connect to open new readings.")}</div> : null;
}
