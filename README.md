sequenceDiagram
    participant User
    participant Frontend (page.tsx)
    participant API (trpc/routers/_app.ts)
    participant Inngest Function (functions.ts)
    participant AI Agent (@inngest/agent-kit)

    User->>Frontend (page.tsx): Enter input and click submit
    Frontend (page.tsx)->>API (trpc/routers/_app.ts): invoke({ value })
    API (trpc/routers/_app.ts)->>Inngest Function (functions.ts): Trigger with { value }
    Inngest Function (functions.ts)->>AI Agent (@inngest/agent-kit): Run agent with prompt using value
    AI Agent (@inngest/agent-kit)-->>Inngest Function (functions.ts): Return generated code
    Inngest Function (functions.ts)-->>API (trpc/routers/_app.ts): Respond with agent output
    API (trpc/routers/_app.ts)-->>Frontend (page.tsx): Return result
    Frontend (page.tsx)-->>User: Display generated code


## Getting Started


# 📋 Project To-Do List

## 🚀 Stack (current & planned)
- **Next.js 15** + **React 19**
- **Tailwind v4** + **shadcn/ui**
- **tRPC** for full-stack type safety
- **Prisma** + **Neon (PostgreSQL)**
- **Inngest** (background jobs only)
- **CodeRabbit** for AI PR reviews
- **E2B** cloud sandboxes, Docker sandbox templating
- **AI models:** OpenAI, Anthropic, Grok
- **Auth & Billing (planned):** Clerk
- **Web3 (planned):** wagmi + viem + WalletConnect/RainbowKit
- **Smart Contracts (planned):** Foundry/Hardhat on **Base** (testnet → mainnet)

---

## ✅ Completed
- [x] Initialize Next.js 15 + React 19
- [x] Configure Tailwind v4 + shadcn/ui
- [x] Set up Prisma + Neon connection
- [x] tRPC scaffolding
- [x] Inngest installed for background jobs
- [x] CodeRabbit enabled for PRs
- [x] Model providers wiring (OpenAI/~~Anthropic/Grok~~) with safe fallbacks

---

## 🛠 In Progress
- [ ] Inngest: wire up first background job (e.g., async model run + status polling)
- [ ] Live project preview URLs
- [ ] Prompt-to-component/app generator MVP
- [ ] Preview + code-explorer toggle polish
- [ ] E2B + Docker sandbox base images

---

## 🔐 Auth & Billing (Clerk)
- [ ] Install Clerk SDKs (Next.js app router)
- [ ] Env/config: keys, middleware, protected routes
- [ ] tRPC auth context + procedures (server-side)
- [ ] Billing flows (checkout portal, webhooks, metering)
- [ ] Role/permission model (creator, admin)

---

## 🔗 Web3 Integration (Base network)
- [ ] Choose wallet stack: **wagmi v2 + viem + RainbowKit**
- [ ] Chain config: **Base Sepolia** (testnet) + Base mainnet
- [ ] Wallet connect UI (connect/disconnect, network switch)
- [ ] Server-safe verification (SIWE or Wagmi message-verify) → map to app user
- [ ] Prisma schema: `wallets`, `onchain_sessions`, `transactions`
- [ ] tRPC procedures for nonce, sign-in, address linking
- [ ] Transaction service: viem client, gas/error handling, retries via Inngest

---

## 🧾 Smart Contracts (Base)
- [ ] Pick toolchain: **Foundry** (forge/cast) or Hardhat
- [ ] Repo layout: `/contracts` with tests + CI
- [ ] Implement initial contract(s) (ERC-20/721/1155 or custom app logic)
- [ ] Events: emit for off-chain indexing (e.g., `ActionExecuted`, `CreditUsed`)
- [ ] Deploy to **Base Sepolia**
- [ ] CI job for test + static analysis (slither/solhint)
- [ ] Verify contracts + export ABIs/artifacts to `/apps/web` for viem
- [ ] Inngest listeners: react to on-chain events (webhook/RPC poll) → update DB
- [ ] Mainnet readiness checklist & deploy to **Base mainnet**

---

## 📦 Data & API
- [ ] Finalize Prisma schema for auth, credits, usage, web3
- [ ] DB migrations + seeding
- [ ] tRPC routers: auth, usage, billing, contracts, jobs
- [ ] Zod types shared across web/app/worker

---

## 🧠 AI Features
- [ ] Credit system: per-request metering; hard/soft limits
- [ ] Prompt-to-component: sandboxed eval via E2B
- [ ] Rate limiting + abuse detection

---

## 🧪 Quality & DX
- [ ] Testing: Vitest/Playwright for web; Foundry tests for contracts
- [ ] ESLint/Prettier config & CI
- [ ] GitHub Actions: typecheck, test, build, contract tests
- [ ] CodeRabbit rules tuning (labels, auto-review scopes)

---

## 📚 Docs
- [ ] Contributor setup (env, scripts, seeds)
- [ ] Runbook: local dev, Inngest dev server, E2B, Docker sandbox
- [ ] Web3 guide: wallets, test funds, deploy, ABI sync
- [ ] Security notes: key management, RPC providers, SIWE

---

## 🚀 Deployment
- [ ] Select hosting (Vercel/Fly/etc.) + build cache
- [ ] Secrets management (env, preview vs prod)
- [ ] Inngest prod environment + schedules
- [ ] Observability: logs, traces, metrics, on-chain event dashboards

---

### How to use this list
1. Edit this `README.md` to update statuses.
2. Convert `[ ]` → `[x]` when done.
3. For larger items, create a GitHub Issue and link it here.



