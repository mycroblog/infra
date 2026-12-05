# GitHub Actions から OpenTofu を実行するための IAM ロール (GitHub OIDC)。
# service/gcp/ci.tf と同じく、plan 用は mycroblog/infra の全ての ref (PR 含む) から読み取り専用で、
# apply 用は production environment からのみ引き受けられる。
# ロールが無いと CI から AWS を操作できないため、このファイルの初回 apply は手元から行った。
locals {
  # immutable subject が有効なため、sub は `repo:<owner>@<owner_id>/<repo>@<repo_id>:...` 形式になる
  github_subject_prefix = "repo:mycroblog@346242925/infra@1435572834"
}

resource "aws_iam_openid_connect_provider" "github_actions" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "tofu_plan_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github_actions.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.github_subject_prefix}:*"]
    }
  }
}

data "aws_iam_policy_document" "tofu_apply_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github_actions.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.github_subject_prefix}:environment:production"]
    }
  }
}

resource "aws_iam_role" "tofu_plan" {
  name               = "tofu-plan"
  description        = "OpenTofu plan (GitHub Actions)"
  assume_role_policy = data.aws_iam_policy_document.tofu_plan_trust.json
}

resource "aws_iam_role" "tofu_apply" {
  name               = "tofu-apply"
  description        = "OpenTofu apply (GitHub Actions)"
  assume_role_policy = data.aws_iam_policy_document.tofu_apply_trust.json
}

resource "aws_iam_role_policy_attachment" "tofu_plan" {
  role       = aws_iam_role.tofu_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy_attachment" "tofu_apply" {
  role       = aws_iam_role.tofu_apply.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

output "github_actions_plan_role_arn" {
  value = aws_iam_role.tofu_plan.arn
}

output "github_actions_apply_role_arn" {
  value = aws_iam_role.tofu_apply.arn
}

# メンバーアカウントの tofu-plan / tofu-apply。管理アカウントの同名のロールからのみ引き受けられる。
# メンバーアカウントのリソースは、管理アカウントの認証情報からこれらを引き受けて操作する。
# 初回は手元から OrganizationAccountAccessRole 経由で apply した。
data "aws_iam_policy_document" "member_tofu_trust" {
  for_each = toset(["tofu-plan", "tofu-apply"])

  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${local.management_account_id}:role/${each.key}"]
    }
  }
}

resource "aws_iam_role" "mycroblog_com_tofu_plan" {
  provider = aws.mycroblog_com

  name               = "tofu-plan"
  description        = "OpenTofu plan (GitHub Actions)"
  assume_role_policy = data.aws_iam_policy_document.member_tofu_trust["tofu-plan"].json
}

resource "aws_iam_role" "mycroblog_com_tofu_apply" {
  provider = aws.mycroblog_com

  name               = "tofu-apply"
  description        = "OpenTofu apply (GitHub Actions)"
  assume_role_policy = data.aws_iam_policy_document.member_tofu_trust["tofu-apply"].json
}

resource "aws_iam_role_policy_attachment" "mycroblog_com_tofu_plan" {
  provider = aws.mycroblog_com

  role       = aws_iam_role.mycroblog_com_tofu_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy_attachment" "mycroblog_com_tofu_apply" {
  provider = aws.mycroblog_com

  role       = aws_iam_role.mycroblog_com_tofu_apply.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# ReadOnlyAccess には sts:AssumeRole が含まれないため、Organization 内の tofu-plan だけを引き受けられるようにする
data "aws_iam_policy_document" "tofu_plan_assume_member" {
  statement {
    actions   = ["sts:AssumeRole"]
    resources = ["arn:aws:iam::*:role/tofu-plan"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceOrgID"
      values   = [aws_organizations_organization.this.id]
    }
  }
}

resource "aws_iam_role_policy" "tofu_plan_assume_member" {
  name   = "assume-member-tofu-plan"
  role   = aws_iam_role.tofu_plan.name
  policy = data.aws_iam_policy_document.tofu_plan_assume_member.json
}
