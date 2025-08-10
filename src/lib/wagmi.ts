import { getDefaultConfig } from '@rainbow-me/rainbowkit'
import { base, baseSepolia } from 'wagmi/chains'

export const config = getDefaultConfig({
  appName: 'Bar Code',
  projectId: 'YOUR_PROJECT_ID', // You can get this from WalletConnect Cloud
  chains: [base, baseSepolia],
  ssr: false,
})

declare module 'wagmi' {
  interface Register {
    config: typeof config
  }
}
