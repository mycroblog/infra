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
