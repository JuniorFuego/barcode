import { TRPCError, initTRPC } from '@trpc/server';
import { type CreateNextContextOptions } from '@trpc/server/adapters/next';
import superjson from 'superjson';
import { prisma } from '@/lib/db';

// This is the context that will be available to all tRPC procedures.
// It's created per-request.
export const createTRPCContext = async (opts: CreateNextContextOptions) => {
  const { req } = opts;

  // Extract the session token from the Authorization header
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return { session: null, user: null, db: prisma };
  }

  const sessionToken = authHeader.split(' ')[1];
  if (!sessionToken) {
    return { session: null, user: null, db: prisma };
  }

  // Find the session in the database
  const session = await prisma.session.findUnique({
    where: { sessionToken },
    include: { user: true },
  });

  // If the session is not found, or has expired, or has no user, return null
  if (!session || !session.user || session.expiresAt < new Date()) {
    return { session: null, user: null, db: prisma };
  }

  // Return the session and user for the context
  return {
    session,
    user: session.user,
    db: prisma,
  };
};

const t = initTRPC.context<typeof createTRPCContext>().create({
  transformer: superjson,
  errorFormatter({ shape }) {
    return shape;
  },
});

export const createTRPCRouter = t.router;

/**
 * Public (unauthenticated) procedure
 */
export const publicProcedure = t.procedure;

/**
 * Reusable middleware to ensure
 * users are logged in
 */
const isAuthed = t.middleware(({ ctx, next }) => {
  if (!ctx.session || !ctx.user) {
    throw new TRPCError({ code: 'UNAUTHORIZED' });
  }
  return next({
    ctx: {
      // infers the `session` as non-nullable
      session: ctx.session,
      user: ctx.user,
    },
  });
});

/**
 * Protected (authenticated) procedure
 */
export const protectedProcedure = t.procedure.use(isAuthed);

export const createCallerFactory = t.createCallerFactory;