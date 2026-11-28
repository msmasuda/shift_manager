FROM node:24-alpine AS base
# Prismaのスキーマエンジン（db push）が使うOpenSSL
RUN apk add --no-cache openssl
ENV NEXT_TELEMETRY_DISABLED=1

FROM base AS deps
WORKDIR /app
# npm ciのpostinstallでprisma generateが走るため、スキーマも先にコピーする
COPY package.json package-lock.json prisma.config.ts ./
COPY prisma ./prisma
RUN npm ci

FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
# src/lib/prisma.tsが読み込み時にPrismaClientを作るため、ビルド中だけダミーのURLを渡す（接続はしない）
RUN DATABASE_URL=postgresql://build:build@127.0.0.1:5432/build npm run build

# 起動前にスキーマを一度だけ適用する（compose.yamlのmigrate）。
# マイグレーションファイルは使わずprisma db pushで反映する。データが消える変更は失敗し、自動では適用しない。
# SEED_DEMO_DATA=trueならデモデータを投入する（組織が1件でもあればseed.tsがスキップする）
FROM base AS migrate
WORKDIR /app
ENV NODE_ENV=production
COPY --from=deps /app/node_modules ./node_modules
COPY package.json prisma.config.ts ./
COPY prisma ./prisma
USER node
CMD ["sh", "-c", "npx prisma db push && if [ \"$SEED_DEMO_DATA\" = true ]; then npx prisma db seed; fi"]

# Webアプリ本体。ターゲット未指定のdocker buildではこのステージになる
FROM base AS runner
WORKDIR /app
ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME=0.0.0.0

RUN addgroup --system --gid 1001 nodejs \
  && adduser --system --uid 1001 nextjs

COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

USER nextjs
EXPOSE 3000

# 認証不要でDBにも触れないAuth.jsのエンドポイントで稼働確認する
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD wget -qO /dev/null http://127.0.0.1:3000/api/auth/providers || exit 1

CMD ["node", "server.js"]
