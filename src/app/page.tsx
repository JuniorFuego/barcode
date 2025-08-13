"use client";

import { Button } from "@/components/ui/button";
import { trpc } from "@/trpc/client";
import { useMutation } from "@tanstack/react-query";
import { toast } from "sonner";
import { useState, useEffect } from "react";
import { Input } from "@/components/ui/input";
import { ConnectWallet } from "@/components/ui/connect-wallet";
import { WalletInfo } from "@/components/ui/wallet-info";
import { useAccount, useSendTransaction } from "wagmi";
import { parseEther } from "viem";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";

const Page = () => {
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);
  const [value, setValue] = useState("");
  const { address } = useAccount();

  const invoke = trpc.invoke.useMutation({
    onSuccess: () => {
      toast.success("Background work started");
    },
  });

  const { mutate: createTransaction } = trpc.transaction.create.useMutation({
    onSuccess: (data) => {
      toast.success("Transaction logged!", {
        description: `Hash: ${data.hash}`,
      });
    },
    onError: (error) => {
      toast.error("Failed to log transaction", {
        description: error.message,
      });
    },
  });

  const { sendTransaction, isPending } = useSendTransaction();

  const handleSendTestTransaction = () => {
    if (!address) {
      toast.error("Please connect your wallet first.");
      return;
    }
    sendTransaction(
      {
        to: address,
        value: parseEther("0"), // Sending 0 ETH
      },
      {
        onSuccess: (hash) => {
          if (!address) return;
          createTransaction({
            hash,
            fromAddress: address,
            toAddress: address, // Sending to self for testing
            value: "0",
          });
        },
        onError: (error) => {
          toast.error("Transaction failed", {
            description: error.message,
          });
        },
      }
    );
  };

  if (!mounted) return null;

  return (
    <div className="p-4 max-w-7xl mx-auto space-y-6">
      <div className="flex items-center justify-between">
        <h1 className="text-3xl font-bold">Bar Code</h1>
        <ConnectWallet />
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div className="space-y-4">
          <h2 className="text-xl font-semibold">Wallet Connection</h2>
          <WalletInfo />
        </div>

        <div className="space-y-4">
          <h2 className="text-xl font-semibold">Background Work</h2>
          <Input value={value} onChange={(e) => setValue(e.target.value)} />
          <Button
            disabled={invoke.isPending}
            onClick={() => invoke.mutate({ value: value })}
          >
            Invoke Background Work
          </Button>
        </div>
      </div>
      
      <div className="space-y-4">
        <h2 className="text-xl font-semibold">On-Chain Actions</h2>
        <Card>
          <CardHeader>
            <CardTitle>Send Transaction</CardTitle>
            <CardDescription>
              Send a test transaction (0 ETH to yourself) to see the full monitoring flow.
            </CardDescription>
          </CardHeader>
          <CardContent>
            <Button
              disabled={isPending}
              onClick={handleSendTestTransaction}
              className="w-full"
            >
              {isPending ? "Sending..." : "Send Test Transaction"}
            </Button>
          </CardContent>
        </Card>
      </div>

      <div className="space-y-4">
        <h2 className="text-xl font-semibold">Transaction History</h2>
        <TransactionList />
      </div>
    </div>
  );
};

type Transaction = {
  id: string;
  hash: string;
  toAddress: string;
  status: 'SUCCESS' | 'FAILED' | 'PENDING';
};

const TransactionList = () => {
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);
  const { data: transactions, isLoading } = trpc.transaction.listByUser.useQuery(undefined, {
    refetchInterval: 5000, // Poll every 5 seconds
  });

  if (!mounted) return null;

  if (isLoading) {
    return <p>Loading transaction history...</p>;
  }

  if (!transactions || transactions.length === 0) {
    return <p>No transactions yet. Send one above to see it here.</p>;
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle>History</CardTitle>
      </CardHeader>
      <CardContent>
        <div className="space-y-4">
            {transactions.map((tx: Transaction) => (
            <div key={tx.id} className="flex justify-between items-center border-b pb-2">
              <div>
              <p className="font-mono text-sm break-all">{tx.hash}</p>
              <p className="text-xs text-muted-foreground">To: {tx.toAddress}</p>
              </div>
              <p className={`text-sm font-medium ${
              tx.status === 'SUCCESS' ? 'text-green-500' :
              tx.status === 'FAILED' ? 'text-red-500' :
              'text-yellow-500'
              }`}>
              {tx.status}
              </p>
            </div>
            ))}
        </div>
      </CardContent>
    </Card>
  );
}

export default Page;