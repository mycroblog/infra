# plugins.mycroblog.dev: mycroblog/plugin が配るプラグインの apt リポジトリ。
# 中身 (deb/publish.sh が apt-ftparchive で作る) は mycroblog/plugin の GitHub Actions がタグ plugins/*/v* から R2 にアップロードする。
# ここではバケット、公開用のドメイン、アップロード用の R2 API トークンと、それを渡す Environment apt を管理する。
#
# バケット mycroblog-plugins は plugins.mycroblog.dev で公開する。
# Cache-Control はアップロード時にオブジェクトごとに付ける (pool/ は immutable、dists/ は no-cache)。
# キャッシュルールや purge 用のトークンは要らない。
#
# apt の署名鍵もここで作り、Environment apt に渡す (signing.tf を参照)。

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
    gpg = {
      source  = "terraform-provider-gpg/gpg"
      version = "~> 0.2"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  backend "gcs" {
    bucket = "mycroblog-tfstate"
    prefix = "app/plugins.mycroblog.dev"
  }
}

locals {
  account_id = "994aaaf195ab62477609d5dd730e0b8f"
  zone_id    = "d1efd91243643b316be9e4fa39dbd265" # mycroblog.dev
  host       = "plugins.mycroblog.dev"

  public_bucket = "mycroblog-plugins"

  repository  = "plugin"
  environment = "apt"
}

# API トークンは環境変数 CLOUDFLARE_API_TOKEN で渡す
provider "cloudflare" {}

# 認証は環境変数 GITHUB_TOKEN (CI では GitHub App のトークン) で渡す
provider "github" {
  owner = "mycroblog"
}
