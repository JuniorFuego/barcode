import { publicProcedure, router } from '../init';
import { z } from 'zod';
import { SiweMessage } from 'siwe';
import { db } from '@/lib/db';
import crypto from 'crypto';

export const authRouter = router({
  getChallenge: publicProcedure.query(async () => {
    const nonce = crypto.randomBytes(32).toString('hex');
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000); // 5 minutes

    const newNonce = await db.nonce.create({
      data: {
        nonce,
        expiresAt,
      },
    });

    return { nonce: newNonce.nonce };
  }),

  verifySignature: publicProcedure
    .input(
      z.object({
        message: z.string(),
        signature: z.string(),
      })
    )
    .mutation(async ({ input }) => {
      try {
        const { message, signature } = input;
        const siweMessage = new SiweMessage(message);

        const { data: fields } = await siweMessage.verify({
          signature: signature as `0x${string}`,
        });

        const nonce = await db.nonce.findUnique({
          where: { nonce: fields.nonce },
        });

        if (!nonce || new Date() > nonce.expiresAt) {
          throw new Error('Invalid or expired nonce.');
        }

        // Invalidate nonce after use
        await db.nonce.delete({ where: { id: nonce.id } });

        // Find or create user
        const user = await db.user.upsert({
          where: { walletAddress: fields.address },
          update: {},
          create: { walletAddress: fields.address },
        });

        // Create session
        const sessionToken = crypto.randomBytes(32).toString('hex');
        const sessionExpiresAt = new Date(
          Date.now() + 7 * 24 * 60 * 60 * 1000 // 7 days
        );

        const session = await db.session.create({
          data: {
            sessionToken,
            userId: user.id,
            expiresAt: sessionExpiresAt,
          },
        });

        return { sessionToken: session.sessionToken };
      } catch (error) {
        console.error(error);
        throw new Error('Signature verification failed.');
      }
    }),
  
  signOut: publicProcedure
    .input(z.object({ sessionToken: z.string() }))
    .mutation(async ({ input }) => {
      await db.session.deleteMany({
        where: { sessionToken: input.sessionToken },
      });
      return { ok: true };
    }),
});
