"use client";

import { useEffect, useRef } from "react";
import { createPortal } from "react-dom";

/** Native modal supplies focus containment, Escape, inert background and focus
 * restoration, including when a reader opens it from an inline verse action. */
export function Modal({ label, onClose, children }: { label: string; onClose: () => void; children: React.ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const dialog = ref.current;
    dialog?.showModal();
    return () => { if (dialog?.open) dialog.close(); };
  }, []);
  return createPortal(<dialog ref={ref} aria-label={label} className="app-modal" onCancel={(event) => { event.preventDefault(); onClose(); }} onClick={(event) => { if (event.target === event.currentTarget) onClose(); }}>{children}</dialog>, document.body);
}
