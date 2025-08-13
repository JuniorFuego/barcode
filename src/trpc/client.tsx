'use client';
// ^-- to make sure we can mount the Provider from a server component
import superjson from 'superjson';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

// Singleton QueryClient to avoid memory leaks and cache loss
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 30 * 1000,
    },
  },
});
import { httpBatchLink } from '@trpc/client';
import { createTRPCReact } from '@trpc/react-query';

import type { AppRouter } from './routers/_app';
export const trpc = createTRPCReact<AppRouter>();
function getUrl() {
  const base = (() => {
    if (typeof window !== 'undefined') return '';
    return process.env.NEXT_PUBLIC_APP_URL;
  })();
  return `${base}/api/trpc`;
}
import { useMemo } from 'react';

export function TRPCReactProvider({ children }: { children: React.ReactNode }) {
  const trpcClient = useMemo(
    () =>
      trpc.createClient({
        links: [
          httpBatchLink({
            url: getUrl(),
            transformer: superjson,
          }),
        ],
      }),
    []
  );
  return (
    <trpc.Provider client={trpcClient} queryClient={queryClient}>
      <QueryClientProvider client={queryClient}>
        {children}
      </QueryClientProvider>
    </trpc.Provider>
  );
}