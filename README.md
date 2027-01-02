# mycroblog/infra

[![OpenTofu](https://github.com/mycroblog/infra/actions/workflows/tofu.yml/badge.svg?branch=main)](https://github.com/mycroblog/infra/actions/workflows/tofu.yml?query=branch%3Amain)
[![Dependabot](https://img.shields.io/badge/dependabot-enabled-025e8c?logo=dependabot)](.github/dependabot.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

mycroblog のインフラを OpenTofu で管理するリポジトリです。

## 構成

| ディレクトリ | 管理対象 |
|---|---|
| `service/gcp` | GCP プロジェクト (tfstate バケット, KMS, CI 用 Workload Identity, Secret Manager, Cloud Identity Group のメンバー, Cloud Billing の BigQuery エクスポート先) と、用途ごとのプロジェクト (`mycroblog-rc-5996`, `mycroblog-mobile-7316`) の作成 |
| `service/aws` | AWS Organization の管理アカウント (Organizations, メンバーアカウントと root の一元管理, SCP, Organization の CloudTrail, GuardDuty, IAM Access Analyzer, IAM Identity Center のユーザー・グループ・許可セット, CI 用の GitHub OIDC ロールとメンバーアカウントで引き受けるロール, 予算) |
| `service/github` | GitHub Organization (リポジトリ設定, ruleset, メンバーとチーム) |
| `service/cloudflare` | Cloudflare (Email Routing によるメーリングリストと個人宛メールの転送、`noreply` 宛メールの破棄、Resend 用の DNS レコード、ドキュメントサイト `my-docs` の Custom Domain と www のリダイレクト、ゾーン全体の設定 (Bot Fight Mode, Always Use HTTPS, SSL モード)) |
| `service/discord` | Discord サーバー (GitHub のリポジトリごとの通知チャンネルとリポジトリの Webhook, サーバーごとのアラートチャンネル)。Bot はサーバーに手動で招待し、トークンを Secret Manager の `discord-bot-token` に登録している |
| `app/*` | アプリケーションごとのリソース |
| `app/mycroblog.com` | mycroblog.com (AWS の mycroblog-com アカウントの ap-southeast-1。mycroblog-aws による ECS on Fargate とその前段の CloudFront と ALB, Neon の DB, SES のメール (DKIM, DMARC, バウンス通知), Route 53 のドメインとホストゾーン, AWS と Cloudflare の料金取り込み (Cost Explorer の権限と Billing Read の API トークン), フォームを守る Cloudflare Turnstile, アラームの Discord への通知, アカウントの S3 パブリックアクセスブロックと EBS の既定の暗号化) |
| `app/mobile` | mycroblog/mobile の Firebase (Android / iOS アプリの登録, 通知の中継サーバーが FCM に送信するための SA, CI が App Distribution に配布するための Workload Identity と SA, 中継サーバーのデプロイ用の Cloudflare の API トークンと mycroblog/mobile の Environment `relay` の変数, テスターの申し込みのデータベース (D1) と管理ページの Cloudflare Access, 招待用の SA, サイトと管理ページのデプロイ用の API トークンと Environment `site`) |
| `app/nightly.mycroblog.dev` | 未使用。backend と暗号化の設定だけで、リソースはまだない |
| `app/plugins.mycroblog.dev` | mycroblog/plugin の apt リポジトリ (R2 のバケット, Custom Domain と `/` の書き換え, アップロード用の R2 API トークン, 署名鍵と mycroblog/plugin の Environment `apt`) |
| `app/rc.mycroblog.dev` | リリース候補を動かす rc.mycroblog.dev (GCP の `mycroblog-rc-5996` の asia-southeast1。mycroblog-gcp による Cloud Run, domain mapping と、Cloudflare の proxy 越しに配信するメディア用の `rc-media.mycroblog.dev`, Neon の DB, GCP と Neon の料金取り込み, アラートの Discord への通知) |
| `app/status.mycroblog.dev` | 各サービスの死活監視とステータスページ (Better Stack の監視とステータスページ, `status.mycroblog.dev` の DNS レコード) |
| `app/themes.mycroblog.dev` | mycroblog/theme のテーマカタログ (Custom Domain, R2 のバケット, デプロイ用の API トークンと mycroblog/theme の Environment `production`) |
| `members.yaml` | メンバーと所属リスト。上記の各サービスに同期される |

- state は GCS バケット `mycroblog-tfstate` に保存し、Cloud KMS で暗号化しています。暗号化設定 (`encryption.tf`) は全ディレクトリで同一内容にしてください (CI で検査しています)。
- 外部サービスの認証情報は GitHub Secrets ではなく GCP Secret Manager に置いています。
- OpenTofu のバージョンは `.tool-versions` で管理しています。

## 変更の流れ

1. ブランチを作って PR を出すと、変更のあったディレクトリで `tofu plan` が実行され、結果が PR にコメントされます。
2. `main` にマージすると `tofu apply` が実行されます。apply は `production` environment の承認が必要です。

PR を作成できるのは collaborator のみで、Issue は無効にしています。

## メンバーの追加

1. 転送先メールアドレスを Secret Manager の `member-emails` に登録します。
   値は全メンバー分の `{"<GitHub login>": "<email>"}` 形式の JSON で、既存のメンバーを含めた全体を新しいバージョンとして登録します。

   ```sh
   gcloud secrets versions access latest --secret=member-emails --project=mycroblog \
     | jq '. + {"<GitHub login>": "<email>"}' \
     | gcloud secrets versions add member-emails --data-file=- --project=mycroblog
   ```

   メールアドレスは公開リポジトリに置かないため、`members.yaml` には書きません。
   登録より先に `members.yaml` を変更すると plan が失敗します。

2. `members.yaml` にメンバーを追加する PR を作ります。

   ```yaml
   members:
     <GitHub login>:
       github_role: member              # admin にすると Organization の owner
       google_account: <name>@mycroblog.dev
       lists:
         - dev
   ```

3. マージして apply すると、以下が行われます。
   - GitHub Organization への招待が送られ、`lists` と同名のチームに追加されます。
   - Cloudflare から転送先アドレスの確認メールが届きます。本人がリンクを開くまで、メーリングリストと個人宛のメールは転送されません。
   - `google_account` が `@mycroblog.dev` のアドレスであれば、そのアドレス宛のメールが転送先アドレスへ転送されます。
   - `lists` に `gcp-billing-admins` / `gcp-organization-admins` / `aws-administrator` があれば、同名の Cloud Identity Group に追加されます。
   - `lists` に `service/aws/identitycenter.tf` の `account_assignments` で使うリスト (`aws-administrator` など) があれば、IAM Identity Center にユーザー (ユーザー名は `google_account`) が作られ、同名のグループに追加されます。Google の SAML でサインインできます。

### メンバーの削除

`members.yaml` から削除してマージすると、Organization・チーム・Cloud Identity Group から外れます。
その後 `member-emails` からも削除してください。Cloudflare の転送先アドレスは apply で削除されます。

### メーリングリストの追加

`members.yaml` の `lists` に追加すると、`<name>@mycroblog.dev` のメーリングリストと同名の GitHub チームが作成されます。
Cloud Identity Group と同期する場合は、`service/gcp/groups.tf` の `cloud_identity_groups` に Group を追加してください。
Group がまだ無ければ、同じファイルの `google_cloud_identity_group.list` に追加すると作成されます。

## バージョンアップのお知らせ

`rc.mycroblog.dev` と `mycroblog.com` のバージョンを上げて apply が成功すると、`.github/workflows/announce-upgrade.yml` が次の処理をします。

1. サーバーが新しいバージョンで応答するのを確かめ、「mycroblog vX.Y.Z has arrived」という英語のお知らせを公開します。本文は GitHub の Release ページへのリンクです。
2. 以前のバージョンの同じ形のタイトルのお知らせを取り下げます。それ以外のお知らせには触りません。

認証には [mycroblog/auth-action](https://github.com/mycroblog/auth-action) を使い、サーバーの認証情報はどこにも保存していません。サーバーは、アプリの Trust Policy に合う GitHub の ID トークンを持つジョブにだけ、1 時間有効なアクセストークンを発行します。

### サーバーの設定

サーバーごとに 1 回だけ行います。

1. お知らせ用のアカウントを作り、`manage_announcements` だけを持つロールを付けます。
2. そのアカウントでサインインし、「設定 → アプリ」で公開クライアント (シークレットなし) のアプリを登録します。スコープは `admin:manage_announcements` だけにします。
3. アプリのページで Trust Policy を追加し、クライアント ID をワークフローの `client-id` に書きます。

   | 項目 | 値 |
   |---|---|
   | ジョブの実行環境 | GitHub Actions |
   | Owner / リポジトリ | `mycroblog` / `infra` |
   | 対象 | ブランチ `main` |
   | Owner ID / リポジトリ ID | `346242925` / `1435572834` |
   | スコープ | `admin:manage_announcements` |

4. Actions の「Announce upgrade」を `main` で手動実行して確かめます。今のバージョンのお知らせがまだなければ公開され、利用者に通知が届きます。

## ライセンス

[MIT License](LICENSE)
