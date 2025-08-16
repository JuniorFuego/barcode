'use client'

import { useAccount } from 'wagmi'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'

export function WalletInfo() {
  const { address, isConnected } = useAccount()

  if (!isConnected || !address) {
    return null
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle>Wallet Connected</CardTitle>
      </CardHeader>
      <CardContent>
        <div>
          <p className="text-sm font-medium text-muted-foreground">Address</p>
          <p className="font-mono text-sm break-all">{address}</p>
        </div>
      </CardContent>
    </Card>
  )
}
