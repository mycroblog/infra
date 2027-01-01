# mycroblog.com: mycroblog の正式版。AWS の mycroblog-com アカウントの ap-southeast-1 に置く。
# DB の Neon に東京リージョンがないため、rc と同じくシンガポールに寄せている。
# mycroblog-com アカウントの認証情報で実行する。mycroblog-aws のマイグレーション (migrate.sh) は apply する環境の
# 認証情報で aws CLI を実行するため、provider の assume_role ではなく、実行する環境そのものがこのアカウントである必要がある。
# CI では管理アカウントのロールから、このアカウントの tofu-plan / tofu-apply を引き受ける (aws-account-id、.github/workflows/tofu.yml)。
# 手元では mycroblog-com のプロファイルで実行する (例: AWS_PROFILE=mycroblog-com tofu plan)。

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # billing.tf の Cloudflare の料金取り込み用のトークンと、captcha.tf の Turnstile のウィジェット
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    # discord.tf と betterstack.tf の Lambda の zip を作る
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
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
    prefix = "app/mycroblog.com"
  }
}

locals {
  account_id = "368838190480" # mycroblog-com
  region     = "ap-southeast-1"
  domain     = "mycroblog.com"
}

provider "aws" {
  region              = local.region
  allowed_account_ids = [local.account_id]

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}

# API トークンは環境変数 CLOUDFLARE_API_TOKEN で渡す
provider "cloudflare" {}

# API キーは環境変数 NEON_API_KEY で渡す
provider "neon" {}

# Bot トークンは環境変数 DISCORD_TOKEN で渡す (Secret Manager の discord-bot-token)
provider "discord" {}

# Route 53 Domains、CloudFront の証明書 (mycroblog.tf)、リージョンごとの設定 (EBS) 用
provider "aws" {
  alias               = "us_east_1"
  region              = "us-east-1"
  allowed_account_ids = [local.account_id]

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}
