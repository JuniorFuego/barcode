import { z } from 'zod';
import { publicProcedure, createTRPCRouter } from '../init';
import { inngest } from '@/inngest/client';
import { authRouter } from './auth';
import { transactionRouter } from './transaction';

export const appRouter = createTRPCRouter({
  auth: authRouter,
  transaction: transactionRouter,
  invoke: publicProcedure
    .input(
      z.object({
        value: z.string(),
        }),
    )
    .mutation(async ({ input }) => {
      await inngest.send({
        name: 'test/hello.world',
        data: {
          value: input.value,
        }
      })

      return { ok: "success" }
    }),

  createAI: publicProcedure
    .input(
      z.object({
        text: z.string(),
      }),
    )
    .query((opts) => {
      return {
        greeting: `hello ${opts.input.text}`,
      };
    }),
});
// export type definition of API
export type AppRouter = typeof appRouter;