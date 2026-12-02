# シフト管理アプリ

バイト・アルバイトのシフトを管理する Web アプリです。

## 本番環境

**URL**: https://shift-manager-five-ashy.vercel.app

### デモ用ログイン情報

シードデータとして以下のアカウントが登録済みです（パスワードは共通）。

| 組織 | メールアドレス | ロール |
|------|--------------|--------|
| サンプルカフェ | `yamada@cafe.example.com` | 管理者 |
| サンプルカフェ | `sato@cafe.example.com` | メンバー |
| サンプルカフェ | `suzuki@cafe.example.com` | メンバー |
| サンプルベーカリー | `nakamura@bakery.example.com` | 管理者 |
| サンプルベーカリー | `kobayashi@bakery.example.com` | メンバー |

**共通パスワード**: `password123`

## 構成

- **フレームワーク**: Next.js 15 App Router + TypeScript
- **バックエンド**: Next.js Route Handlers（`src/app/api/`）— 別プロセス不要
- **DB**: ローカル: PostgreSQL（Docker）／ 本番: Vercel Postgres
- **ORM**: Prisma v7（`@prisma/adapter-pg` 経由）
- **認証**: Auth.js v5（メール＋パスワード認証、Google OAuth はオプション）
- **ホスティング**: Vercel

## 機能

### 管理者向け（`/admin`）
- シフトの作成・編集・削除
- ドラッグ＆ドロップで別の日にシフトを移動
- 日ごとの最低出勤人数を設定し、不足時に警告を表示
- 営業時間カバレッジチェック
- 希望休・有給の管理
- シフト一覧の Excel エクスポート
- 組織設定（`/admin/organization`）

### 一般向け
- 自分のシフトを確認（`/my-shifts`）
- 月次スケジュール閲覧（`/schedule`）

### 認証
- メールアドレス＋パスワードでログイン（事前登録制）
- Google OAuth（`AUTH_GOOGLE_ID` を設定した場合のみ有効）

## ローカル開発セットアップ

### 1. 環境変数

開発用のDBは、複数のアプリで共有するPostgreSQL（[`msmasuda/shared-db`](https://github.com/msmasuda/shared-db)、ローカルは`~/Projects/shared-db`）の`shift_manager`で、Docker版のアプリと共用です。共有DBのPostgreSQLは`127.0.0.1:5432`にだけ公開しているので、`npm run dev`からはそこへ接続します（LANからは接続できません）。共有DBは常時稼働させておきます。

```bash
cp .env.docker.example .env.docker.local   # Docker版の設定（AUTH_URL=http://localhost:3200、シークレットを生成）
cp .env.example .env                       # npm run dev の設定
```

`.env` を編集して以下を設定します（`DATABASE_URL`のユーザー・パスワード・DB名は`.env.docker.local`と同じ値）:

| 変数 | 説明 |
|------|------|
| `DATABASE_URL` | PostgreSQL 接続 URL |
| `AUTH_SECRET` | JWT 署名用シークレット（`openssl rand -base64 32` で生成） |
| `AUTH_GOOGLE_ID` | Google OAuth クライアント ID（任意） |
| `AUTH_GOOGLE_SECRET` | Google OAuth クライアントシークレット（任意） |

### 2. DB のセットアップ

初回は共有DBにこのアプリ用のDBとユーザーを作ります。パスワードは`.env.docker.local`の`POSTGRES_PASSWORD`と同じにします。

```bash
(cd ~/Projects/shared-db && APP_DB_PASSWORD=$(grep ^POSTGRES_PASSWORD= ~/Projects/shift_manager/.env.docker.local | cut -d= -f2) scripts/create-app-db.sh shift_manager)
npm install
npx prisma db push         # スキーマを DB に適用
npx prisma db seed         # 開発用シードデータを投入（組織が1件でもあればスキップ）
```

Docker版では、`migrate`を実行するとスキーマ反映と（`SEED_DEMO_DATA=true`なら）シード投入を行います（「Docker Compose」を参照）。

### 3. 開発サーバーの起動

```bash
npm run dev
```

ブラウザで http://localhost:3000 を開きます。

## Docker Compose

ルートの`compose.yaml`で`web`（`Dockerfile`のNext.js standalone）を起動します。`migrate`（`prisma db push`を一度実行して終了。`SEED_DEMO_DATA=true`ならデモデータも投入）はプロファイル付きで`docker compose up`では起動しないため、初回とスキーマを変えたときだけ`docker compose --profile migrate run --rm migrate`で実行します。イメージの更新は`docker compose --profile migrate build migrate`です。`--rm`で終了したコンテナを残さないため、Dockgeでスタックが「終了済み」と表示されません。設定は`.env.docker.example`を参照してください。

- PostgreSQLは共有DB（`shared-db`）を使います。外部ネットワーク`shared-db`経由で`shared-postgres`へ接続するため、共有DBが起動していないとアプリは起動しません
- ローカルでは`npm run dev`とE2Eも同じ`shift_manager`に接続するため、開発サーバー（3000番）とDocker版（3200番）は同じデータを使います
- Composeのプロジェクト名は`shift_manager_app`に固定しています
- `prisma db push`はデータが消えるスキーマ変更では失敗します。その場合は内容を確認したうえで手動で反映してください
- デモデータは組織が1件でもあれば投入されません

### ローカル

`npm run dev`用の`.env`とは設定が異なるため、`.env.docker.local`（Git管理外）を別に作り、`--env-file`で指定します。

```bash
cp .env.docker.example .env.docker.local
# AUTH_URL=http://localhost:3200 とし、POSTGRES_PASSWORD・AUTH_SECRETを生成して設定する
# 共有DBにDBとユーザーを作る（「ローカル開発セットアップ」の2.。作成済みなら不要）
docker compose --env-file .env.docker.local --profile migrate build migrate   # ここから2行は初回とスキーマ変更時のみ
docker compose --env-file .env.docker.local --profile migrate run --rm migrate
docker compose --env-file .env.docker.local up -d --build
```

- URLは`http://localhost:3200`です。開発サーバー（3000番）と同時に起動できます
- 停止は`docker compose --env-file .env.docker.local down`です。DBのデータは共有DB側にあるため消えません

### 検証環境（192.168.100.2）

Dockgeのスタック`/opt/stacks/shift_manager_app`で動かします。URLは`http://192.168.100.2:3200`です。DBは同じサーバーの共有DBのスタック`/opt/stacks/shared-db`を使います。イメージは検証サーバー上でビルドします。

ソースを更新して再起動する手順:

```bash
rsync -az --delete --filter='P .env' \
  --exclude=.git --exclude=node_modules --exclude=.next --include=.env.docker.example --exclude='.env*' \
  --exclude='*.tsbuildinfo' --exclude=test-results --exclude=playwright-report --exclude='e2e/.auth/*.json' \
  ./ 192.168.100.2:/opt/stacks/shift_manager_app/
ssh 192.168.100.2 'cd /opt/stacks/shift_manager_app && docker compose --profile migrate build migrate && docker compose --profile migrate run --rm migrate'   # スキーマを変えたときのみ
ssh 192.168.100.2 'cd /opt/stacks/shift_manager_app && docker compose up -d --build'
```

Dockgeの画面で`compose.yaml`を編集・保存しないでください。保存するとYAMLが書き直され、`ports`などの引用符が外れたりアンカーが展開されたりします。

初回はサーバー側でディレクトリを作り（`sudo mkdir /opt/stacks/shift_manager_app && sudo chown $USER: /opt/stacks/shift_manager_app`）、rsync後に`.env.docker.example`を`.env`へコピーしてシークレットを生成・設定します（`.env`はrsyncで上書き・削除されません）。共有DBには、ローカルと同じく`scripts/create-app-db.sh`でDBとユーザーを作ります。

検証環境の制約:

- HTTPで公開するため`AUTH_URL=http://192.168.100.2:3200`とします。`Strict-Transport-Security`ヘッダーは付きますが、HTTPではブラウザが無視します
- GoogleのOAuthはIPアドレスのURLを登録できないため、Googleログインは使えません
- リバースプロキシを置いていないため`X-Forwarded-For`が付かず、ログイン試行の回数制限は全員が同じ送信元（`unknown`）として数えられます。また利用者が自分で付けたヘッダーで送信元を偽れるため、LANの外へ公開しないでください

## 認証

### 仕組み

- **事前登録制**: DB に登録済みのメールアドレスのみサインイン可能
- **セッション**: JWT 方式（DB にセッションを保存しない）
- **ロール**: `ADMIN`（管理者）/ `MEMBER`（一般）をセッションに含める

### Google OAuth の追加設定（任意）

`AUTH_GOOGLE_ID` を設定した場合、Google アカウントでもログイン可能になります。

1. [Google Cloud Console](https://console.cloud.google.com/) で OAuth 2.0 クライアントを作成
2. 承認済みリダイレクト URI に追加:
   ```
   https://あなたのドメイン/api/auth/callback/google
   ```
3. 環境変数に設定:
   ```
   AUTH_GOOGLE_ID=<クライアント ID>
   AUTH_GOOGLE_SECRET=<クライアントシークレット>
   ```

## 本番デプロイ（Vercel）

### 必要な環境変数

| 変数 | 説明 |
|------|------|
| `DATABASE_URL` | Vercel Postgres の接続 URL（Storage 連携で自動設定） |
| `AUTH_SECRET` | `openssl rand -base64 32` で生成 |

### DB の初期化

```bash
DATABASE_URL="<本番の接続URL>" npx prisma db push
DATABASE_URL="<本番の接続URL>" npx prisma db seed
```

## スクリプト

| コマンド | 説明 |
|----------|------|
| `npm run dev` | 開発サーバー起動（:3000） |
| `npm run build` | 本番ビルド |
| `npm run lint` | ESLint |
| `npm test` | ユニットテスト（Vitest） |
| `npm run test:e2e` | E2E テスト（Playwright） |
| `npx prisma studio` | Prisma Studio（DB GUI） |
| `npx prisma db push` | スキーマを DB に適用 |
| `npx prisma db seed` | 開発用シードデータ投入 |
