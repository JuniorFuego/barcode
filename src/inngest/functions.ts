import { openai, createAgent } from "@inngest/agent-kit";
import { inngest } from "./client";
import { Sandbox } from "@e2b/code-interpreter";
import { stepsSchemas } from "inngest/api/schema";
import { getSandbox } from "./utils";
import { db } from "@/lib/db";
import { config } from "@/lib/wagmi";
import { getPublicClient } from "wagmi/actions";
import { TransactionStatus } from "@prisma/client";
 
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

    const publicClient = getPublicClient(config);

    if (!publicClient) {
      throw new Error("Public client not available");
    }

    try {
      await step.run("wait-for-transaction", async () => {
        const receipt = await publicClient.waitForTransactionReceipt({ hash });
        return receipt;
      });

      await step.run("update-db-success", async () => {
        await db.transaction.update({
          where: { id: transactionId },
          data: { status: TransactionStatus.SUCCESS },
        });
      });

      return { status: "SUCCESS" };
    } catch (e) {
      await step.run("update-db-failed", async () => {
        await db.transaction.update({
          where: { id: transactionId },
          data: { status: TransactionStatus.FAILED },
        });
      });
      
      return { status: "FAILED" };
    }
  }
);