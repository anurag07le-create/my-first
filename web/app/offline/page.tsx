import { IconShirt } from '@/components/icons';

export const metadata = { title: 'Offline — My First' };

export default function OfflinePage() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-3 bg-bg px-6 text-center">
      <div className="flex h-16 w-16 items-center justify-center rounded-[18px] bg-brand-gradient">
        <IconShirt size={32} className="text-white" />
      </div>
      <h1 className="font-head text-2xl font-extrabold text-ink">You&apos;re offline</h1>
      <p className="max-w-sm text-sm text-muted">
        My First needs a connection to load live workshop data. Reconnect and try again.
      </p>
    </main>
  );
}
