terraform {
  required_providers {
    discord = {
      source = "kirchdev/discord"
      # v0.x で破壊的変更がありうるため完全一致で固定し、Dependabot の PR で上げる
      version = "0.11.0"
    }
    # リポジトリの Webhook を Discord に向けるために使う (github.tf)
    github = {
      source  = "integrations/github"
      version = "~> 6.0"
    }
  }

  backend "gcs" {
    bucket = "mycroblog-tfstate"
    prefix = "service/discord"
  }
}

locals {
  server_id = "1569670558696734841"
}

# Bot トークンは環境変数 DISCORD_TOKEN で渡す (Secret Manager の discord-bot-token)
provider "discord" {}

# トークンは環境変数 GITHUB_TOKEN で渡す (CI では tofu-plan / tofu-apply の GitHub App のトークン)
provider "github" {
  owner = "mycroblog"
}
