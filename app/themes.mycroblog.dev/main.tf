# themes.mycroblog.dev: mycroblog/theme のテーマカタログ。
# Worker mycroblog-themes (SPA の静的アセットと、/shots/ のスクリーンショットを R2 から返す) は、mycroblog/theme の
# GitHub Actions (environment production) が main への push で wrangler deploy する (mycroblog/theme の deploy/)。
# ここではドメイン、バケット、デプロイ用の API トークンと、それを渡す Environment production を管理する。

terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    github = {
      source  = "integrations/github"
      version = "~> 6.0"
    }
  }

  backend "gcs" {
    bucket = "mycroblog-tfstate"
    prefix = "app/themes.mycroblog.dev"
  }
}

locals {
  account_id = "994aaaf195ab62477609d5dd730e0b8f"
  zone_id    = "d1efd91243643b316be9e4fa39dbd265" # mycroblog.dev
  host       = "themes.mycroblog.dev"

  # mycroblog/theme の deploy/wrangler.jsonc の name
  worker = "mycroblog-themes"

  # mycroblog/theme の deploy/wrangler.jsonc と揃える
  bucket = "mycroblog-themes"

  repository  = "theme"
  environment = "production"
}

# API トークンは環境変数 CLOUDFLARE_API_TOKEN で渡す
provider "cloudflare" {}

# 認証は環境変数 GITHUB_TOKEN (CI では GitHub App のトークン) で渡す
provider "github" {
  owner = "mycroblog"
}
