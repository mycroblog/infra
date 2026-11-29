# rc.mycroblog.dev: リリース候補 (RC) を継続的に動かすインスタンス。
# mycroblog/my の deploy/opentofu/examples/gcp-cloud-run-neon をもとに、以下を変えている。
#   - DB: Neon を db-neon で作る (Free プラン)
#   - KEK: Cloud KMS に置く
#   - 入口: Cloudflare の proxy + Cloud Run の domain mapping
#   - メディア: rc-media.mycroblog.dev から Cloudflare のキャッシュ越しに配信する
#   - 監視: monitoring-gcp を入れる
#   - 課金: billing section ではなく settings で、mycroblog にある BigQuery エクスポートを読む
# 手順は mycroblog/my の docs/operations/deploy-google-cloud.md を参照。
# 公開モジュール mycroblog-gcp を使い、Neon と billing の権限だけを root に置いている。
# apply するマシン (CI) に gcloud と jq が必要 (migrate.sh)。

terraform {
  required_version = ">= 1.11"

  required_providers {
    # mycroblog-gcp が < 8.0 に固定しているため、他のディレクトリ (~> 8.0) とは揃えていない
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    # db-neon が完全一致で固定している
    neon = {
      source  = "kislerdm/neon"
      version = "0.18.0"
    }
  }

  backend "gcs" {
    bucket = "mycroblog-tfstate"
    prefix = "app/rc.mycroblog.dev"
  }
}

locals {
  project_id = "mycroblog-rc-5996" # service/gcp/rc.tf で作成
  region     = "asia-southeast1"   # Neon (aws-ap-southeast-1) の近く

  host       = "rc.mycroblog.dev"
  media_host = "rc-media.mycroblog.dev" # Universal SSL の対象になるよう 1 階層にしている

  # サーバーのイメージ。変えると apply がアップグレードになる (module "mycroblog" を参照)
  version      = "0.1.0-rc.14"
  image_digest = "sha256:4fb9b0d31dddd02d60db60c1cad9cb9262eddee95cab7cd8aafef5d0f293fec7"

  cloudflare_zone_id = "d1efd91243643b316be9e4fa39dbd265" # mycroblog.dev
  neon_org_id        = "org-summer-tree-22909412"
}

provider "google" {
  project = local.project_id
  region  = local.region
}

# API トークンは環境変数 CLOUDFLARE_API_TOKEN で渡す
provider "cloudflare" {}

# API キーは環境変数 NEON_API_KEY で渡す
provider "neon" {}

variable "console_enabled" {
  description = "console ジョブを作る。使う間だけ -var console_enabled=true で apply する"
  type        = bool
  default     = false
}

# 公開モジュール mycroblog-gcp。ref と image.version は同じリリースに揃えること。
# image を変えた apply がアップグレードになる。apply 中に migrate.sh がマイグレーションジョブで my upgrade を実行し、
# 成功してからサービスが新しいイメージに移る。失敗すると apply がそこで止まり、サービスは前のリビジョンのまま。
# 同じイメージで apply し直すとマイグレーションから再実行される。
# データを消すリリースでは、upgrade.allow_destructive_for にそのバージョンを入れると my upgrade に -allow-destructive が付く
# (version と一致するときだけ効くので、残しておいても次のリリースでは効かない)。
module "mycroblog" {
  source = "git::https://github.com/mycroblog/my.git//deploy/opentofu/mycroblog-gcp?ref=v0.1.0-rc.14&depth=1"

  project_id = local.project_id
  region     = local.region
  host       = local.host
  image = {
    version = local.version
    digest  = local.image_digest
  }
  console_enabled = var.console_enabled

  # Cloud Run は Host でルーティングする。Cloudflare で Host を書き換えられるのは Enterprise プランだけなので、
  # Cloudflare は ghs.googlehosted.com に接続し、各ホストの domain mapping で受ける (host_header_override = false)。
  # apply する SA (tofu-apply) が Search Console で mycroblog.dev の確認済み所有者になっている必要がある。
  # run.app の URL も開いたままだが、origin secret のないリクエストはサーバーが拒否する。
  # ゾーンには phase ごとに ruleset が 1 つしか作れないため、rc-media のルールは rc の ruleset に入る (モジュールが扱う)。
  ingress = {
    kind       = "cloudflare"
    media_host = local.media_host
  }
  cloudflare = {
    zone_id = local.cloudflare_zone_id
    proxied = local.cloudflare_proxied
  }

  # Neon は下の module "db" で作り、URL を root の secret version で書き込む
  database = {
    kind   = "external"
    pooled = true
  }
  kek = { kind = "kms" }

  # Neon の Free プランは月 100 CU-h まで。毎分の tick では compute が止まらず使い切る。
  # uptime check でも DB を起こすため、両方で枠に収まるよう 20 分ごとにしている (定期ジョブは最大 20 分遅れる)
  queue = { tick_schedule = "*/20 * * * *" }

  media = { bucket_name = "${local.project_id}-media" }

  # Resend の SMTP。mycroblog.dev は service/cloudflare/dns.tf で Resend のドメイン認証を済ませている。
  # パスワード (Resend の API キー) は my-smtp-password に手動で登録する
  mail = {
    from = "noreply@mycroblog.dev"
    smtp = {
      host     = "smtp.resend.com"
      port     = 587
      username = "resend"
    }
  }

  # uptime check はモジュールの既定の /health/live を使う。DB に触れないので Neon を起こさず、Free プランの枠を使わない。
  # そのぶん DB の障害は外からは見えない。MyNotReady と HTTP のアラートは、何かがサーバーを呼んだときに気づく
  monitoring = {
    notification_emails = ["ops@mycroblog.dev"]
    # Free プランの 1 GB から余裕を引いた値
    database_size_limit_bytes = 800 * 1000 * 1000
  }

  # billing section は書き出し先のデータセットがデプロイと同じプロジェクトにある前提のため使わない (下の billing を参照)
  billing = null

  settings = merge(local.billing_settings, {
    # ボイスチャットは P2P。音声はブラウザ同士で直接やり取りし、サーバーは接続のためのメッセージだけを中継する。
    # voice_ice_transport_policy は既定の all のため、参加者同士が互いの IP アドレスを知りうる (プライバシーポリシーに記載)。
    voice                        = "p2p"
    voice_stun_urls              = "stun:stun.cloudflare.com:3478"
    voice_turn                   = "cloudflare"
    voice_turn_cloudflare_key_id = local.voice_turn_key_id
  })
  # my-voice-turn-cloudflare-api-token。Cloudflare の TURN キーの API トークンを手動で登録する (下の voice_turn_key_id を参照)
  secrets = ["voice_turn_cloudflare_api_token"]
}

# domain mapping の証明書は、proxied = false で CNAME (ghs.googlehosted.com) のまま発行された (2026-11-09)。
# proxy 越しで証明書が更新されるかは確認されていない (有効期限は 2027-02-07)。
# 更新に失敗すると、SSL モードが strict のため Cloudflare が 526 を返す。
# その場合は一時的に false に戻して更新させる。false の間はヘッダーが付かないため、サーバーはヘルスチェック以外を 403 で拒否する。
locals {
  cloudflare_proxied = true
}

# ボイスチャット (voice = p2p) の TURN。ブラウザ同士が直接つながらないときに音声を中継する。料金は月 1,000 GB まで無料 (2026-10 時点)。
# キーは Cloudflare のダッシュボード (Realtime > TURN Server) で作り、API トークンを my-voice-turn-cloudflare-api-token に手動で登録している。
# cloudflare_calls_turn_app で作ると、provider (5.28.1) がトークンを state に残さず、後から取り出せなくなったため。
locals {
  voice_turn_key_id = "a9f031aba0f079531203ad3ffff94642"
}

# ---------------------------------------------------------------------------------------------------------------------------------
# Neon: mycroblog-gcp には Neon の kind がないため、ここで作って mycroblog-gcp が作る空の secret に URL を書き込む。
# パスワードが state に入る。provider は unmaintained (db-neon の README 参照)。
# internal のモジュールは入出力の互換性が保証されないため、ref を上げるときはリリース間の差分を確認すること。

module "db" {
  source = "git::https://github.com/mycroblog/my.git//deploy/opentofu/modules/internal/db-neon?ref=v0.1.0-rc.14&depth=1"

  org_id    = local.neon_org_id
  region_id = "aws-ap-southeast-1"
  # mycroblog-gcp の secret の名前 (<name>-database-url)。ここでは backend として使わないため、出力の URL だけを読む
  url_secret_id        = "my-database-url"
  pooled_url_secret_id = "my-database-url-pooled"
}

resource "google_secret_manager_secret_version" "database_url" {
  secret                 = "projects/${local.project_id}/secrets/my-database-url"
  secret_data_wo         = module.db.connection_uri
  secret_data_wo_version = 1
  deletion_policy        = "ABANDON"
}

resource "google_secret_manager_secret_version" "database_url_pooled" {
  secret                 = "projects/${local.project_id}/secrets/my-database-url-pooled"
  secret_data_wo         = module.db.connection_uri_pooler
  secret_data_wo_version = 1
  deletion_policy        = "ABANDON"
}

# ---------------------------------------------------------------------------------------------------------------------------------
# GCP の利用料金の取り込み。Cloud Billing の BigQuery エクスポートは請求先アカウント単位で、
# 書き出し先のデータセットは mycroblog にある (service/gcp/billing.tf)。
# ここではその閲覧権限と、rc でのクエリの実行権限をサーバーの SA に与え、MY_BILLING_GCP_PROJECTS で rc のプロジェクトの分だけを取り込む。
# mycroblog-gcp の billing section は別プロジェクトのデータセットを扱えないため、billing-gcp と同じ設定と権限をここで持つ。

locals {
  # mycroblog-gcp の app が作るサーバーの SA (<name>-server)
  server_service_account = "my-server@${local.project_id}.iam.gserviceaccount.com"

  billing_settings = {
    billing_sources    = "gcp"
    billing_gcp_method = "bigquery"
    # Cloud Billing は請求先アカウントの ID のハイフンを _ に置き換える
    billing_gcp_table = "mycroblog.billing_export.gcp_billing_export_v1_013C46_7FFDEE_81C265"
    # クエリは rc で実行し、スキャン量も rc に計上する
    billing_gcp_query_project = local.project_id
    # 請求先アカウントには mycroblog などの他のプロジェクトもあるため、rc の分だけを取り込む
    billing_gcp_projects = local.project_id
  }
}

resource "google_project_iam_member" "billing_query" {
  project = local.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${local.server_service_account}"
}

# IAM のリソースはデータセットのポリシーを書き換えて Google のエクスポート用のエントリを消すため、アクセスエントリで与える
resource "google_bigquery_dataset_access" "billing" {
  project       = "mycroblog"
  dataset_id    = "billing_export"
  role          = "READER"
  user_by_email = local.server_service_account
}

# ---------------------------------------------------------------------------------------------------------------------------------
# modules/internal の個別モジュールから mycroblog-gcp への移行 (2026-11)。apply 済みになったら消してよい

moved {
  from = random_password.origin_secret
  to   = module.mycroblog.random_password.origin_secret
}

moved {
  from = module.secrets
  to   = module.mycroblog.module.secrets
}

moved {
  from = module.secrets.google_secret_manager_secret_version.written["database_url"]
  to   = google_secret_manager_secret_version.database_url
}

moved {
  from = module.secrets.google_secret_manager_secret_version.written["database_url_pooled"]
  to   = google_secret_manager_secret_version.database_url_pooled
}

moved {
  from = module.kek
  to   = module.mycroblog.module.kek_kms
}

moved {
  from = module.queue
  to   = module.mycroblog.module.queue_cloud_tasks
}

moved {
  from = module.blob
  to   = module.mycroblog.module.media_gcs
}

moved {
  from = module.stream
  to   = module.mycroblog.module.stream_pubsub
}

moved {
  from = module.mail
  to   = module.mycroblog.module.mail
}

moved {
  from = module.domain_mapping_app
  to   = module.mycroblog.module.ingress_domain_mapping
}

moved {
  from = module.domain_mapping_media
  to   = module.mycroblog.module.media_origin
}

moved {
  from = module.media
  to   = module.mycroblog.module.ingress_media
}

moved {
  from = module.ingress
  to   = module.mycroblog.module.ingress_cloudflare
}

moved {
  from = module.monitoring
  to   = module.mycroblog.module.monitoring
}

moved {
  from = module.observability
  to   = module.mycroblog.module.observability
}

moved {
  from = module.app
  to   = module.mycroblog.module.app
}

moved {
  from = module.app.google_project_iam_member.backend["mycroblog-rc-5996/roles/bigquery.jobUser"]
  to   = google_project_iam_member.billing_query
}

moved {
  from = module.app.google_bigquery_dataset_access.backend["projects/mycroblog/datasets/billing_export/READER"]
  to   = google_bigquery_dataset_access.billing
}

output "console" {
  description = "console.sh に渡す: tofu output -json console | .terraform/modules/mycroblog/deploy/opentofu/console.sh <my のコマンド>"
  value       = module.mycroblog.console
}

output "service_uri" {
  value = module.mycroblog.service_uri
}
