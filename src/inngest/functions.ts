import { openai, createAgent } from "@inngest/agent-kit";
import { inngest } from "./client";
import { Sandbox } from "@e2b/code-interpreter";
import { getSandbox } from "./utils";
import { prisma } from "@/lib/db";
import { createPublicClient, http } from 'viem';
import { mainnet } from 'viem/chains'; // or import the appropriate chain
import { TransactionStatus } from "@/generated/prisma";
 
export const helloWorld = inngest.createFunction(
  { id: "hello-world" },
  { event: "test/hello.world" },
  async ({ event, step }) => {
    const sandboxId = await step.run("get-sandbox-id", async () => {
    const sandbox = await Sandbox.create("bar-code-nextjs-test-2");
    return sandbox.sandboxId;
    });
    const codeAgent = createAgent({
        name: "code-agent",
        system: "You are an expert next.js developer. You write the best react code whcih is readable and maintainable. You write simple Next.js & React snippets",
        model: openai({model: "gpt-4o"}),
    });

    const output = await codeAgent.run(
        `Write the following snippet: ${event.data.value}`,
    );

    const sandboxUrl = await step.run("get-sandbox-url", async () => {
      const sandbox = await getSandbox(sandboxId);
        const host = sandbox.getHost(3000);
        return `https://${host}`;
    })
    
    return { output, sandboxUrl }; 

  },
);

export const monitorTransaction = inngest.createFunction(
  { id: "monitor-transaction" },
  { event: "transaction.submitted" },
  async ({ event, step }) => {
    const { transactionId, hash } = event.data as {
      transactionId: number;
      hash: `0x${string}`;
    };


    const { chainId } = event.data as { chainId: number };
    // Resolve RPC URL from env map or lookup by chainId
    const rpcUrl = process.env[`RPC_HTTP_${chainId}`];
    if (!rpcUrl) {
      throw new Error(`Missing RPC URL for chainId=${chainId}`);
    }
    const publicClient = createPublicClient({
      // Dynamically construct a minimal Chain object; for full typing, map chainId → viem Chain
      chain: {
        id: chainId,
        name: `chain-${chainId}`,
        nativeCurrency: { name: 'ETH', symbol: 'ETH', decimals: 18 },
        rpcUrls: {
          default: { http: [rpcUrl] },
          public:  { http: [rpcUrl] },
        },
      } as import('viem').Chain,
      transport: http(rpcUrl),
    });

    if (!publicClient) {
      throw new Error("Public client not available");
    }

    try {
      const receipt = await step.run("wait-for-transaction", async () => {
        const maxAttempts = 3;
        const delayMs = 2_000;
        let lastErr: unknown;
        for (let attempt = 1; attempt <= maxAttempts; attempt++) {
          try {
            return await publicClient.waitForTransactionReceipt({
              hash,
              timeout: 60_000,
            });
          } catch (err) {
            lastErr = err;
            if (attempt < maxAttempts) {
              await new Promise((r) => setTimeout(r, delayMs));
            }
          }
        }
        throw lastErr;
      });

      const status = receipt.status === 'success' ? TransactionStatus.SUCCESS : TransactionStatus.FAILED;

      await step.run("update-db-status", async () => {
        await prisma.transaction.update({
          where: { id: transactionId },
          data: { status },
        });
      });

      return { status: status === TransactionStatus.SUCCESS ? "SUCCESS" : "FAILED" };
    } catch {
      await step.run("update-db-failed", async () => {
        await prisma.transaction.update({
          where: { id: transactionId },
          data: { status: TransactionStatus.FAILED },
        });
      });
      
      return { status: "FAILED" };
    }
  }
);