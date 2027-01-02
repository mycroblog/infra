# mycroblog/mobile (iOS / Android アプリ) の Firebase。
# 通知で FCM を使うのは Android だけで、iOS は中継サーバーが APNs に直接送る
# (mycroblog/mobile の docs/adr/0005-push-relay.md)。iOS アプリの登録は、ベータ版の配布 (distribution.tf) とクラッシュの記録 (Crashlytics) に使う。

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    # google_firebase_* が beta にしかない
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 8.0"
    }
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
    prefix = "app/mobile"
  }
}

locals {
  project_id   = "mycroblog-mobile-7316" # service/gcp/mobile.tf で作成
  package_name = "dev.mycroblog.app"     # mycroblog/mobile の app/and/app/build.gradle.kts の applicationId
  bundle_id    = "dev.mycroblog.app"     # mycroblog/mobile の app/ios/project.yml の PRODUCT_BUNDLE_IDENTIFIER
}

provider "google" {
  project = local.project_id
}

provider "google-beta" {
  project = local.project_id
}

# API トークンは環境変数 CLOUDFLARE_API_TOKEN で渡す
provider "cloudflare" {}

# 認証は環境変数 GITHUB_TOKEN (CI では GitHub App のトークン) で渡す
provider "github" {
  owner = "mycroblog"
}
