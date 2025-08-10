"use client";

import { Button } from "@/components/ui/button";
import { useTRPC } from "@/trpc/client";
import { useMutation } from "@tanstack/react-query";
import { toast } from "sonner";
import { useState } from "react";
import { Input } from "@/components/ui/input";
import { ConnectWallet } from "@/components/ui/connect-wallet";
import { WalletInfo } from "@/components/ui/wallet-info";

const Page = () => {
  const [value, setValue] = useState("");

  const trpc = useTRPC();
  const invoke = useMutation(trpc.invoke.mutationOptions({
    onSuccess: () => {
      toast.success("Background work strted")
    }
  }));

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
          <Button disabled={invoke.isPending} onClick={() => invoke.mutate({ value: value })}>
            Invoke Background Work    
          </Button>
        </div>
      </div>
    </div>
  );
};

export default Page;