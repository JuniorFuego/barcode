import { publicProcedure, protectedProcedure, createTRPCRouter } from '../init';
import { z } from 'zod';
import { SiweMessage } from 'siwe';
import { prisma } from '@/lib/db';
import crypto from 'crypto';

export const authRouter = createTRPCRouter({
  getSession: publicProcedure.query(async ({ ctx }) => {
    // Return user info if session exists, else null
    if (!ctx.session || !ctx.user) {
      return { user: null, session: null };
    }
    return { user: ctx.user, session: ctx.session };
  }),
  getChallenge: publicProcedure.query(async () => {
    const nonce = crypto.randomBytes(32).toString('hex');
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000); // 5 minutes

    const newNonce = await prisma.nonce.create({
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
          domain:
            process.env.NODE_ENV === 'production'
              ? process.env.NEXT_PUBLIC_APP_DOMAIN!
              : (process.env.NEXT_PUBLIC_APP_DOMAIN || 'localhost:3000'),
        });

        const nonce = await prisma.nonce.findUnique({
          where: { nonce: fields.nonce },
        });

        if (!nonce || new Date() > nonce.expiresAt) {
          throw new Error('Invalid or expired nonce.');
        }

        // Invalidate nonce after use
        await prisma.nonce.delete({ where: { id: nonce.id } });

        // Find or create user
        const user = await prisma.user.upsert({
          where: { walletAddress: fields.address },
          update: {},
          create: { walletAddress: fields.address },
        });

        // Create session
        const sessionToken = crypto.randomBytes(32).toString('hex');
        const sessionExpiresAt = new Date(
          Date.now() + 7 * 24 * 60 * 60 * 1000 // 7 days
        );

        const session = await prisma.session.create({
          data: {
            sessionToken,
            userId: user.id,
            expiresAt: sessionExpiresAt,
          },
        });

        return { sessionToken: session.sessionToken };
      } catch (error) {
        if (error instanceof Error) {
          console.error('Signature verification error:', error.message);
          if (error.message.includes('Invalid or expired nonce')) {
            throw new Error('Invalid or expired nonce.');
          }
        }
        throw new Error('Signature verification failed.');
      }
    }),
  
  signOut: protectedProcedure
    .mutation(async ({ ctx }) => {
      if (!ctx.session) throw new Error('No session found');
      await prisma.session.deleteMany({
        where: {
          sessionToken: ctx.session.sessionToken,
          userId: ctx.user.id // Ensure user can only delete their own sessions
        },
      });
      return { ok: true };
    }),
});
