import { protectedProcedure, router } from '../init';
import { z } from 'zod';
import { db } from '@/lib/db';
import { TransactionStatus } from '@prisma/client';
import { inngest } from '@/inngest/client';

export const transactionRouter = router({
  create: protectedProcedure
    .input(
      z.object({
        hash: z.string(),
        fromAddress: z.string(),
        toAddress: z.string(),
        value: z.string(),
      })
    )
    .mutation(async ({ ctx, input }) => {
      const { user } = ctx;
      const { hash, fromAddress, toAddress, value } = input;

      const transaction = await db.transaction.create({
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
      await inngest.send({
        name: 'transaction.submitted',
        data: {
          transactionId: transaction.id,
          hash: transaction.hash,
        },
      });

      return transaction;
    }),

  listByUser: protectedProcedure.query(async ({ ctx }) => {
    const { user } = ctx;

    const transactions = await db.transaction.findMany({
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
