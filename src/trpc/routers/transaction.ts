import { protectedProcedure, createTRPCRouter } from '../init';
import { z } from 'zod';
import { prisma } from '@/lib/db';
import { TransactionStatus } from '@/generated/prisma';
import { inngest } from '@/inngest/client';

export const transactionRouter = createTRPCRouter({
  create: protectedProcedure
    .input(
      z.object({
        hash: z.string(),
        fromAddress: z.string().regex(/^0x[a-fA-F0-9]{40}$/, "Invalid Ethereum address"),
        toAddress: z.string().regex(/^0x[a-fA-F0-9]{40}$/, "Invalid Ethereum address"),
        value: z.string().regex(/^\d+(\.\d+)?$/, "Invalid numeric value"),
      })
    )
    .mutation(async ({ ctx, input }) => {

      const { user } = ctx;
      const { hash, fromAddress, toAddress, value } = input;

      // Check if transaction already exists
      const existingTransaction = await prisma.transaction.findUnique({
        where: { hash },
      });

      if (existingTransaction) {
        throw new Error('Transaction already exists');
      }

      const transaction = await prisma.transaction.create({
        data: {
          hash,
          fromAddress,
          toAddress,
          value,
          status: TransactionStatus.PENDING,
          userId: user.id,
        },
      });


      // Trigger Inngest function to monitor the transaction
      try {
        await inngest.send({
          name: 'transaction.submitted',
          data: {
            transactionId: transaction.id,
            hash: transaction.hash,
          },
        });
      } catch (error) {
        // Log the error but don't fail the transaction creation
        console.error('Failed to trigger transaction monitoring:', error);
        // Optionally update the transaction status to indicate monitoring failure
        await prisma.transaction.update({
          where: { id: transaction.id },
          data: { status: TransactionStatus.FAILED },
        });
      }

      return transaction;
    }),

  listByUser: protectedProcedure.query(async ({ ctx }) => {
    const { user } = ctx;

    const transactions = await prisma.transaction.findMany({
      where: {
        userId: user.id,
      },
      orderBy: {
        createdAt: 'desc',
      },
    });

    return transactions;
  }),
});
