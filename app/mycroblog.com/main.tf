# mycroblog.com: mycroblog の正式版。AWS の mycroblog-com アカウントの ap-southeast-1 に置く。
# DB の Neon に東京リージョンがないため、rc と同じくシンガポールに寄せている。
# 管理アカウントの認証情報から、mycroblog-com アカウントのロールを引き受けて操作する (service/aws/ci.tf)。
# 手元では管理アカウントのプロファイルで実行する (例: AWS_PROFILE=mycroblog tofu plan)。

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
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

# CI では plan / apply のジョブがそれぞれ tofu-plan / tofu-apply を渡す (.github/workflows/tofu.yml)。
# 手元では管理アカウントの AdministratorAccess から OrganizationAccountAccessRole を引き受ける。
variable "member_account_role" {
  type    = string
  default = "OrganizationAccountAccessRole"
}

provider "aws" {
  region              = local.region
  allowed_account_ids = [local.account_id]

  assume_role {
    role_arn = "arn:aws:iam::${local.account_id}:role/${var.member_account_role}"
  }

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}

# API キーは環境変数 NEON_API_KEY で渡す
provider "neon" {}

# Route 53 Domains と、リージョンごとの設定 (EBS) 用
provider "aws" {
  alias               = "us_east_1"
  region              = "us-east-1"
  allowed_account_ids = [local.account_id]

  assume_role {
    role_arn = "arn:aws:iam::${local.account_id}:role/${var.member_account_role}"
  }

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}
