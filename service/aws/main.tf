terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "gcs" {
    bucket = "mycroblog-tfstate"
    prefix = "service/aws"
  }
}

locals {
  # Organization の管理アカウント。Organization 全体の管理 (Organizations, IAM Identity Center, CloudTrail, GuardDuty, 予算など) と
  # CI のロールだけを置き、ワークロードは置かない
  management_account_id = "787286314396"
  # IAM Identity Center のホームリージョン
  region = "ap-northeast-1"
  # メンバーアカウントで使えるリージョン (scp.tf)。us-east-1 は CloudFront の証明書などで必要になる。
  # ap-southeast-1 は mycroblog.com を Neon (東京リージョンがない) の近くに置くため
  allowed_regions = ["ap-northeast-1", "ap-southeast-1", "us-east-1"]

  directory = yamldecode(file("${path.module}/../../members.yaml"))
}

# メンバーアカウントで引き受けるロール。
# CI では plan / apply のジョブがそれぞれ tofu-plan / tofu-apply を渡す (.github/workflows/tofu.yml)。
# 手元では管理アカウントの AdministratorAccess から OrganizationAccountAccessRole を引き受ける。
variable "member_account_role" {
  type    = string
  default = "OrganizationAccountAccessRole"
}

provider "aws" {
  region              = local.region
  allowed_account_ids = [local.management_account_id]

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}

# リージョンごとに有効化するサービス (GuardDuty) 用
provider "aws" {
  alias               = "us_east_1"
  region              = "us-east-1"
  allowed_account_ids = [local.management_account_id]

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}

provider "aws" {
  alias               = "mycroblog_com"
  region              = local.region
  allowed_account_ids = [aws_organizations_account.mycroblog_com.id]

  assume_role {
    role_arn = "arn:aws:iam::${aws_organizations_account.mycroblog_com.id}:role/${var.member_account_role}"
  }

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}

provider "aws" {
  alias               = "ap_southeast_1"
  region              = "ap-southeast-1"
  allowed_account_ids = [local.management_account_id]

  default_tags {
    tags = {
      ManagedBy = "mycroblog/infra"
    }
  }
}
