# rc.mycroblog.dev: リリース候補 (RC) を継続的に動かすインスタンス。
# mycroblog/my の deploy/opentofu/examples/gcp-cloud-run-neon をもとに、以下を変えている。
#   - DB: Neon を db-neon で作る (Free プラン)
#   - KEK: Cloud KMS に置く
#   - 入口: Cloud Run の domain mapping (Cloudflare の proxy を外す移行の途中。下の host_proxied を参照)
#   - メディア: rc-media.mycroblog.dev から Cloudflare のキャッシュ越しに配信する
#   - 監視: monitoring-gcp を入れる
#   - 課金: billing section ではなく settings で、mycroblog にある BigQuery エクスポートを読む
# 手順は mycroblog/my の docs/operations/deploy-google-cloud.md を参照。
# 公開モジュール mycroblog-gcp を使い、Neon、billing の権限、Neon の料金を取り込むプラグイン (billing-neon.tf)、
# Discord への通知 (discord.tf) を root に置いている。
# apply するマシン (CI) に gcloud と jq が必要 (migrate.sh)。

terraform {
  required_version = ">= 1.11"

  required_providers {
    # mycroblog-gcp が >= 8.0, < 9.0 に固定している
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    # discord.tf の Webhook。v0.x のため service/discord と同じく完全一致で固定する
    discord = {
      source  = "kirchdev/discord"
      version = "0.11.0"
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
  version      = "0.5.5"
  image_digest = "sha256:2f9cc83d7df97b1d86e594e8c64edd7d9d8756e93699655f4cc033325857f8ac"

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

# Bot トークンは環境変数 DISCORD_TOKEN で渡す (Secret Manager の discord-bot-token)
provider "discord" {}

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
  source = "git::https://github.com/mycroblog/my.git//deploy/opentofu/mycroblog-gcp?ref=v0.5.5&depth=1"

  project_id = local.project_id
  region     = local.region
  host       = local.host
  image = {
    version = local.version
    digest  = local.image_digest
  }
  console_enabled = var.console_enabled

  # rc.mycroblog.dev は Cloud Run の domain mapping で直接受ける。DNS レコードはモジュールが作らないため、下で管理する。
  # rc-media は Cloudflare のキャッシュ越しに配信する。Cloudflare で Host を書き換えられるのは Enterprise プランだけなので、
  # こちらも ghs.googlehosted.com に接続し、rc-media の domain mapping で受ける。
  # apply する SA (tofu-apply) が Search Console で mycroblog.dev の確認済み所有者になっている必要がある。
  # domain mapping ではヘッダーを足せないため、run.app の URL も含めて誰でもサーバーに直接つなげる。
  ingress = {
    kind       = "domain-mapping"
    media_host = local.media_host
  }
  # ingress.kind が domain-mapping のとき、ここの proxied は rc-media だけに効く
  cloudflare = {
    zone_id = local.cloudflare_zone_id
    proxied = true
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
    # Discord の #rc-mycroblog-dev (discord.tf)
    notification_channels = [google_monitoring_notification_channel.discord.id]
    # page のアラートだけ Better Stack の Incident にもする (betterstack.tf)
    page_notification_channels = [google_monitoring_notification_channel.betterstack.id]
    # Free プランの 1 GB から余裕を引いた値
    database_size_limit_bytes = 800 * 1000 * 1000
    # MyRemoteMediaCacheOverLimit のしきい値。リモートメディアのキャッシュの上限 4 GiB の 1.2 倍。
    # 上限そのものは DB のインスタンス設定 remote_media_cache_max_bytes で、ここからは変えられない
    # (管理画面の /admin/settings/federation で 4096 MiB にする)。変えるときは両方を揃えること
    remote_media_cache_limit_bytes = floor(1.2 * 4 * 1024 * 1024 * 1024)
  }

  # _Trace はコンソールの Trace explorer で us に作られていた。場所は変えられず、プロジェクトに 1 つしか持てないため、
  # モジュールの既定の region (asia-southeast1) ではなく us を指定している
  # server_spans: Cloud Run が記録するリクエストのトレースの下に、サーバー自身のスパン (リクエスト、クエリ、ジョブ、配送) を足す。
  # サーバーが Telemetry API に直接送り、記録したリクエストは応答の前に送るぶん 1 往復遅くなる
  observability = {
    trace_location = "us"
    server_spans   = true
  }

  # billing section は書き出し先のデータセットがデプロイと同じプロジェクトにある前提のため使わない (下の billing を参照)
  billing = null

  settings = merge(local.billing_settings, local.plugin_billing_settings, {
    # app/status.mycroblog.dev の Better Stack のステータスページ。/instance、サインイン画面、エラーページとメンテナンスページからリンクする。
    # DB ではなく設定から読むため、DB に届かないときも表示される
    status_page_url = "https://status.mycroblog.dev"

    # 調査のため、親のサンプリングのないリクエストとジョブをすべて記録する (既定は 0.01)。
    # rc は 1 分に 1 リクエスト程度なので、既定では 1 時間に 1 件も記録されないことがある。調査が終わったら外す
    traces_sample_ratio = "1"

    # ボイスチャットは P2P。音声はブラウザ同士で直接やり取りし、サーバーは接続のためのメッセージだけを中継する。
    # voice_ice_transport_policy は既定の all のため、参加者同士が互いの IP アドレスを知りうる (プライバシーポリシーに記載)。
    voice                        = "p2p"
    voice_stun_urls              = "stun:stun.cloudflare.com:3478"
    voice_turn                   = "cloudflare"
    voice_turn_cloudflare_key_id = local.voice_turn_key_id
  })
  secrets = [
    # my-voice-turn-cloudflare-api-token。Cloudflare の TURN キーの API トークンを手動で登録する (下の voice_turn_key_id を参照)
    "voice_turn_cloudflare_api_token",
    # my-plugin-billing-token。my-billing-neon と同じ secret を読む。手動で登録する (billing-neon.tf を参照)
    "plugin_billing_token",
  ]
}

# ---------------------------------------------------------------------------------------------------------------------------------
# rc.mycroblog.dev の DNS と、Cloudflare の proxy を外す移行 (2027-01)
#   1. サーバーが origin secret を要求しないようにする。proxy とヘッダーは残す (この状態)
#   2. host_proxied を false にして、domain mapping で直接受ける。問題があれば true に戻す
#   3. cloudflare_ruleset.origin_secret、my-origin-secret とその権限、moved ブロックを消す
# 1 と 2 を同時に行うと、サーバーが origin secret を要求したままヘッダーが付かなくなり、403 を返す時間ができる。
#
# domain mapping の証明書は、proxy なしの CNAME (ghs.googlehosted.com) で発行された (2026-11-09。有効期限は 2027-02-07)。
# proxy 越しで更新されるかは確認されていない。rc-media は proxy 越しのままなので、更新に失敗すると
# (SSL モードが strict のため) Cloudflare が 526 を返す。その場合は上の cloudflare.proxied を一時的に false にして更新させる。

locals {
  host_proxied = true
}

resource "cloudflare_dns_record" "host" {
  zone_id = local.cloudflare_zone_id
  name    = local.host
  type    = "CNAME"
  content = "ghs.googlehosted.com"
  proxied = local.host_proxied
  ttl     = 1 # 自動
}

# サーバーの新しいリビジョンに切り替わるまで、古いリビジョンが要求するヘッダーを付け続ける。
# 値を生成する random_password はモジュールの中にあって引き継げず、この移行で消える。
# そのため、ルールは Cloudflare にある今の中身のまま残し (ignore_changes)、ここには書かない。
resource "cloudflare_ruleset" "origin_secret" {
  zone_id = local.cloudflare_zone_id
  name    = "my origin secret"
  kind    = "zone"
  phase   = "http_request_late_transform"
  rules   = []

  lifecycle {
    ignore_changes = [rules]
  }
}

# 古いリビジョンは起動時にこの secret を読む。モジュールに任せるとサービスの更新より先に削除され、
# その間に起動したインスタンスが失敗するため、移行が終わるまでここで残す。
resource "google_secret_manager_secret" "origin_secret" {
  project   = local.project_id
  secret_id = "my-origin-secret"

  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_iam_member" "origin_secret" {
  project   = local.project_id
  secret_id = google_secret_manager_secret.origin_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${local.server_service_account}"
}

moved {
  from = module.mycroblog.module.secrets.google_secret_manager_secret.this["my-origin-secret"]
  to   = google_secret_manager_secret.origin_secret
}

moved {
  from = module.mycroblog.module.app.google_secret_manager_secret_iam_member.server["my-origin-secret"]
  to   = google_secret_manager_secret_iam_member.origin_secret
}

moved {
  from = module.mycroblog.module.ingress_cloudflare.cloudflare_dns_record.host
  to   = cloudflare_dns_record.host
}

moved {
  from = module.mycroblog.module.ingress_cloudflare.cloudflare_ruleset.transform
  to   = cloudflare_ruleset.origin_secret
}

# ゾーンには phase ごとに ruleset が 1 つしか作れない。作り直すと衝突するため、rc-media 用の ruleset として引き継ぐ
moved {
  from = module.mycroblog.module.ingress_cloudflare.cloudflare_ruleset.cache
  to   = module.mycroblog.module.ingress_media.cloudflare_ruleset.cache
}

moved {
  from = module.mycroblog.module.ingress_cloudflare.cloudflare_ruleset.config
  to   = module.mycroblog.module.ingress_media.cloudflare_ruleset.config
}

moved {
  from = module.mycroblog.module.ingress_cloudflare.cloudflare_ruleset.firewall
  to   = module.mycroblog.module.ingress_media.cloudflare_ruleset.firewall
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
  source = "git::https://github.com/mycroblog/my.git//deploy/opentofu/modules/internal/db-neon?ref=v0.5.5&depth=1"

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

# サービスが使う URL。サーバーの接続プールの上限 (pool_max_conns) を付ける。既定は max(4, CPU 数) で、1 vCPU では 4。
# 接続先は Neon の pooler なので、max_instances (3) 倍の接続を張っても Postgres の max_connections には効かない。
# write-only のため、URL を変えたら secret_data_wo_version を上げる。新しい値は次に起動したインスタンスから使われる
resource "google_secret_manager_secret_version" "database_url_pooled" {
  secret                 = "projects/${local.project_id}/secrets/my-database-url-pooled"
  secret_data_wo         = "${module.db.connection_uri_pooler}${strcontains(module.db.connection_uri_pooler, "?") ? "&" : "?"}pool_max_conns=16"
  secret_data_wo_version = 2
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
    # gcp は下の BigQuery エクスポート、plugin は Neon (billing-neon.tf)
    billing_sources    = "gcp,plugin"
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

output "console" {
  description = "console.sh に渡す: tofu output -json console | .terraform/modules/mycroblog/deploy/opentofu/console.sh <my のコマンド>"
  value       = module.mycroblog.console
}

output "service_uri" {
  value = module.mycroblog.service_uri
}
