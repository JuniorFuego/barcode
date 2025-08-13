'use client'

import { useAccount, useSignMessage } from 'wagmi'
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '@/components/ui/card'
import { Button } from '@/components/ui/button'
import { trpc } from '@/trpc/client';
import { useMutation } from '@tanstack/react-query'
import { useEffect, useState } from 'react'
import { SiweMessage } from 'siwe'
import { toast } from 'sonner'

export function WalletInfo() {
  const { address, chainId, isConnected } = useAccount()
  const { signMessageAsync } = useSignMessage()
  // const trpc = useTRPC() // Remove this if not using a custom context

  // Session state is now managed by the server via httpOnly cookies for better security.
  // Use tRPC to check session state.
  const { data: sessionData, refetch: refetchSession, isLoading: sessionLoading } = trpc.auth.getSession?.useQuery?.() ?? { data: null, refetch: () => {}, isLoading: false };
  const isSignedIn = !!sessionData?.user;


  // Use tRPC React Query hooks for SIWE auth
  const { data: challenge, refetch: refetchChallenge, isLoading: challengeLoading } = trpc.auth.getChallenge.useQuery();
  const verifySignatureMutation = trpc.auth.verifySignature.useMutation({
    onSuccess: async (data) => {
      toast.success('Signed in successfully!');
      await refetchSession();
    },
    onError: () => {
      toast.error('Signature verification failed.');
      refetchChallenge();
    },
  });
  const signOutMutation = trpc.auth.signOut.useMutation({
    onSuccess: async () => {
      toast.success('Signed out.');
      await refetchSession();
    },
  });

  const handleSignIn = async () => {
    if (!address || !chainId || !challenge?.nonce) return;
    try {
      const message = new SiweMessage({
        domain: window.location.host,
        address,
        statement: 'Sign in with Ethereum to the app.',
        uri: window.location.origin,
        version: '1',
        chainId,
        nonce: challenge.nonce,
      });
      const signature = await signMessageAsync({
        message: message.prepareMessage(),
      });
      verifySignatureMutation.mutate({
        message: message.prepareMessage(),
        signature,
      });
    } catch (error) {
      console.error(error);
      toast.error('Sign-in process failed.');
      refetchChallenge();
    }
  };

  const handleSignOut = () => {
    if (!sessionData?.user?.sessionToken) {
      toast.error('No session token found.');
      return;
    }
    signOutMutation.mutate({ sessionToken: sessionData.user.sessionToken });
  };

  if (!isConnected || !address) {
    return null;
  }
  if (sessionLoading) {
    return <p>Loading session...</p>;
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle>Wallet</CardTitle>
        <CardDescription>
          {isSignedIn ? 'You are signed in.' : 'Sign in to access all features.'}
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        <div>
          <p className="text-sm font-medium text-muted-foreground">Address</p>
          <p className="font-mono text-sm break-all">{address}</p>
        </div>
        {isSignedIn ? (
          <Button onClick={handleSignOut} className="w-full" disabled={signOutMutation.isPending}>
            {signOutMutation.isPending ? 'Signing out...' : 'Sign Out'}
          </Button>
        ) : (
          <Button onClick={handleSignIn} disabled={verifySignatureMutation.isPending || challengeLoading} className="w-full">
            {verifySignatureMutation.isPending || challengeLoading ? 'Verifying...' : 'Sign In with Wallet'}
          </Button>
        )}
      </CardContent>
    </Card>
  );
}
