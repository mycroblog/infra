# status.mycroblog.dev: 各サービスの死活監視とステータスページ。
# 監視対象のサービスと同じ基盤 (Cloudflare) で落ちないよう、Better Stack (Uptime) に置く。
# ここでは監視、ステータスページと、status.mycroblog.dev の DNS レコードを管理する。

terraform {
  required_providers {
    betteruptime = {
      source  = "BetterStackHQ/better-uptime"
      version = "~> 0.22"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }

  backend "gcs" {
    bucket = "mycroblog-tfstate"
    prefix = "app/status.mycroblog.dev"
  }
}

locals {
  zone_id = "d1efd91243643b316be9e4fa39dbd265" # mycroblog.dev
  host    = "status.mycroblog.dev"
}

# API トークンは環境変数 BETTERUPTIME_API_TOKEN で渡す
provider "betteruptime" {}

# API トークンは環境変数 CLOUDFLARE_API_TOKEN で渡す
provider "cloudflare" {}
