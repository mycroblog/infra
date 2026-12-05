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
  # Organization の管理アカウント。Organizations と IAM Identity Center のみを置き、ワークロードは置かない
  management_account_id = "787286314396"
  # IAM Identity Center のホームリージョン
  region = "ap-northeast-1"
  # メンバーアカウントで使えるリージョン (scp.tf)。us-east-1 は CloudFront の証明書などで必要になる
  allowed_regions = ["ap-northeast-1", "us-east-1"]

  directory = yamldecode(file("${path.module}/../../members.yaml"))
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
