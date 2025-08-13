'use client'

import { useAccount, useSignMessage } from 'wagmi'
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '@/components/ui/card'
import { Button } from '@/components/ui/button'
import { useTRPC } from '@/trpc/client'
import { useEffect, useState } from 'react'
import { SiweMessage } from 'siwe'
import { toast } from 'sonner'

export function WalletInfo() {
  const { address, chainId, isConnected } = useAccount()
  const { signMessageAsync } = useSignMessage()
  const trpc = useTRPC()

  const [session, setSession] = useState<string | null>(null)

  useEffect(() => {
    const token = localStorage.getItem('session-token')
    if (token) {
      setSession(token)
    }
  }, [])

  const { mutate: verifySignature, isPending: isVerifying } = trpc.auth.verifySignature.useMutation({
    onSuccess: (data) => {
      localStorage.setItem('session-token', data.sessionToken)
      setSession(data.sessionToken)
      toast.success('Signed in successfully!')
    },
    onError: (error) => {
      toast.error('Sign-in failed', { description: error.message })
    },
  })

  const { mutate: signOut } = trpc.auth.signOut.useMutation({
    onSuccess: () => {
      localStorage.removeItem('session-token')
      setSession(null)
      toast.success('Signed out successfully!')
    },
  })

  const handleSignIn = async () => {
    if (!address || !chainId) return

    try {
      const { nonce } = await trpc.auth.getChallenge.query()
      
      const message = new SiweMessage({
        domain: window.location.host,
        address,
        statement: 'Sign in with Ethereum to the app.',
        uri: window.location.origin,
        version: '1',
        chainId,
        nonce,
      })

      const signature = await signMessageAsync({
        message: message.prepareMessage(),
      })

      verifySignature({
        message: message.prepareMessage(),
        signature,
      })
    } catch (error) {
      console.error(error)
      toast.error('Sign-in process failed.')
    }
  }
  
  const handleSignOut = () => {
    if (session) {
      signOut({ sessionToken: session })
    }
  }

  if (!isConnected || !address) {
    return null
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle>Wallet</CardTitle>
        <CardDescription>
          {session ? "You are signed in." : "Sign in to access all features."}
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        <div>
          <p className="text-sm font-medium text-muted-foreground">Address</p>
          <p className="font-mono text-sm break-all">{address}</p>
        </div>
        {session ? (
          <Button onClick={handleSignOut} className="w-full">Sign Out</Button>
        ) : (
          <Button onClick={handleSignIn} disabled={isVerifying} className="w-full">
            {isVerifying ? 'Verifying...' : 'Sign In with Wallet'}
          </Button>
        )}
      </CardContent>
    </Card>
  )
}
