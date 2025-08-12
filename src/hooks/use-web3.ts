'use client'

import { useAccount } from 'wagmi'

export function useWeb3() {
  const { address, isConnected, isConnecting, isDisconnected } = useAccount()

  return {
    // Account state
    address,
    isConnected,
    isConnecting,
    isDisconnected,
  }
}
