'use client';

import { createContext, useCallback, useContext, useState } from 'react';
import { cn } from '@/lib/cn';

interface Toast {
  id: number;
  message: string;
  error?: boolean;
}

interface ToastCtx {
  show: (message: string, opts?: { error?: boolean }) => void;
}

const Ctx = createContext<ToastCtx | null>(null);

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [toasts, setToasts] = useState<Toast[]>([]);

  const show = useCallback((message: string, opts?: { error?: boolean }) => {
    const id = Date.now() + Math.random();
    setToasts((t) => [...t, { id, message, error: opts?.error }]);
    setTimeout(() => setToasts((t) => t.filter((x) => x.id !== id)), 3200);
  }, []);

  return (
    <Ctx.Provider value={{ show }}>
      {children}
      <div className="pointer-events-none fixed inset-x-0 bottom-4 z-[100] flex flex-col items-center gap-2 px-4 sm:bottom-6">
        {toasts.map((t) => (
          <div
            key={t.id}
            className={cn(
              'pointer-events-auto max-w-sm animate-fade-in rounded-md px-4 py-3 text-sm font-medium text-white shadow-soft-lg',
              t.error ? 'bg-danger' : 'bg-[#1F2233]',
            )}
          >
            {t.message}
          </div>
        ))}
      </div>
    </Ctx.Provider>
  );
}

export function useToast(): ToastCtx {
  const c = useContext(Ctx);
  if (!c) throw new Error('useToast must be used within ToastProvider');
  return c;
}
