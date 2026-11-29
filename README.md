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

開発用のDBは、Docker版（後述の「Docker Compose」）のPostgreSQLを使います。

```bash
cp .env.docker.example .env.docker.local   # Docker版の設定（AUTH_URL=http://localhost:3200、シークレットを生成）
cp .env.example .env                       # npm run dev の設定
```

`.env` を編集して以下を設定します（`DATABASE_URL`のパスワードは`.env.docker.local`の`POSTGRES_PASSWORD`と同じ値）:

| 変数 | 説明 |
|------|------|
| `DATABASE_URL` | PostgreSQL 接続 URL |
| `AUTH_SECRET` | JWT 署名用シークレット（`openssl rand -base64 32` で生成） |
| `AUTH_GOOGLE_ID` | Google OAuth クライアント ID（任意） |
| `AUTH_GOOGLE_SECRET` | Google OAuth クライアントシークレット（任意） |

### 2. DB の起動とセットアップ

```bash
docker compose --env-file .env.docker.local up -d --build   # PostgreSQL（＋Docker版アプリ）を起動。スキーマ反映とシード投入も行う
npm install
```

スキーマを変更したときは`npx prisma db push`で反映します。

### 3. 開発サーバーの起動

```bash
npm run dev
```

ブラウザで http://localhost:3000 を開きます。

## Docker Compose

ルートの`compose.yaml`で`postgres`（専用DB、ポートは非公開）、`migrate`（`prisma db push`を一度実行して終了。`SEED_DEMO_DATA=true`ならデモデータも投入）、`web`（`Dockerfile`のNext.js standalone）を起動します。`web`はスキーマ反映の成功後に起動します。設定は`.env.docker.example`を参照してください。

- Composeのプロジェクト名は`shift_manager_app`に固定しています（DBのボリュームは`shift_manager_app_pgdata`）
- `postgres`は`127.0.0.1:5432`（`POSTGRES_PORT`で変更可）にだけ公開します。ローカルでは`npm run dev`とE2Eもこれに接続するため、開発サーバー（3000番）とDocker版（3200番）は同じデータを使います
- `prisma db push`はデータが消えるスキーマ変更では失敗し、`web`は起動しません。その場合は内容を確認したうえで手動で反映してください
- デモデータは組織が1件でもあれば投入されません

### ローカル

`npm run dev`用の`.env`とは設定が異なるため、`.env.docker.local`（Git管理外）を別に作り、`--env-file`で指定します。

```bash
cp .env.docker.example .env.docker.local
# AUTH_URL=http://localhost:3200 とし、POSTGRES_PASSWORD・AUTH_SECRETを生成して設定する
docker compose --env-file .env.docker.local up -d --build
```

- URLは`http://localhost:3200`です。開発サーバー（3000番）と同時に起動できます
- 停止は`docker compose --env-file .env.docker.local down`です。`-v`を付けるとDBのデータも削除します

### 検証環境（192.168.100.2）

Dockgeのスタック`/opt/stacks/shift_manager_app`で動かします。URLは`http://192.168.100.2:3200`です。DBのポートはサーバーの`127.0.0.1`にだけ公開しているため、LANの他の端末からは接続できません。イメージは検証サーバー上でビルドします。

ソースを更新して再起動する手順:

```bash
rsync -az --delete --filter='P .env' \
  --exclude=.git --exclude=node_modules --exclude=.next --include=.env.docker.example --exclude='.env*' \
  --exclude='*.tsbuildinfo' --exclude=test-results --exclude=playwright-report --exclude='e2e/.auth/*.json' \
  ./ 192.168.100.2:/opt/stacks/shift_manager_app/
ssh 192.168.100.2 'cd /opt/stacks/shift_manager_app && docker compose up -d --build'
```

初回はサーバー側でディレクトリを作り（`sudo mkdir /opt/stacks/shift_manager_app && sudo chown $USER: /opt/stacks/shift_manager_app`）、rsync後に`.env.docker.example`を`.env`へコピーしてシークレットを生成・設定します（`.env`はrsyncで上書き・削除されません）。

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
