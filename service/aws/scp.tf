# Service Control Policy。Organization の root に付け、全てのメンバーアカウントに適用する。
# SCP は管理アカウントには効かないため、管理アカウントにはワークロードを置かず、権限は Identity Center で絞る。
data "aws_iam_policy_document" "scp_baseline" {
  statement {
    sid       = "DenyLeaveOrganization"
    effect    = "Deny"
    actions   = ["organizations:LeaveOrganization"]
    resources = ["*"]
  }

  # Organization として有効化したセキュリティサービスをメンバーアカウントから止めさせない
  statement {
    sid    = "ProtectSecurityServices"
    effect = "Deny"
    actions = [
      "cloudtrail:DeleteTrail",
      "cloudtrail:PutEventSelectors",
      "cloudtrail:StopLogging",
      "cloudtrail:UpdateTrail",
      "guardduty:CreateFilter",
      "guardduty:DeleteDetector",
      "guardduty:DeleteMembers",
      "guardduty:DisassociateFromAdministratorAccount",
      "guardduty:DisassociateFromMasterAccount",
      "guardduty:DisassociateMembers",
      "guardduty:StopMonitoringMembers",
      "guardduty:UpdateDetector",
      "guardduty:UpdateFilter",
    ]
    resources = ["*"]
  }
}

# 許可したリージョン以外の操作を拒否する。グローバルサービスは us-east-1 などのエンドポイントを使うため除外する。
# https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps_examples_general.html
data "aws_iam_policy_document" "scp_region" {
  statement {
    sid    = "DenyOutsideAllowedRegions"
    effect = "Deny"
    not_actions = [
      "a4b:*",
      "account:*",
      "acm:*",
      "aws-marketplace-management:*",
      "aws-marketplace:*",
      "aws-portal:*",
      "billing:*",
      "budgets:*",
      "ce:*",
      "chime:*",
      "cloudfront:*",
      "config:*",
      "cur:*",
      "directconnect:*",
      "ec2:DescribeRegions",
      "ec2:DescribeTransitGateways",
      "ec2:DescribeVpnGateways",
      "fms:*",
      "globalaccelerator:*",
      "health:*",
      "iam:*",
      "importexport:*",
      "kms:*",
      "mobileanalytics:*",
      "networkmanager:*",
      "organizations:*",
      "pricing:*",
      "route53-recovery-cluster:*",
      "route53-recovery-control-config:*",
      "route53-recovery-readiness:*",
      "route53:*",
      "route53domains:*",
      "s3:GetAccountPublic*",
      "s3:ListAllMyBuckets",
      "s3:ListMultiRegionAccessPoints",
      "s3:PutAccountPublic*",
      "shield:*",
      "sts:*",
      "support:*",
      "trustedadvisor:*",
      "waf-regional:*",
      "waf:*",
      "wafv2:*",
      "wellarchitected:*",
    ]
    resources = ["*"]

    condition {
      test     = "StringNotEquals"
      variable = "aws:RequestedRegion"
      values   = local.allowed_regions
    }
  }
}

resource "aws_organizations_policy" "baseline" {
  name        = "baseline"
  description = "Organization からの離脱とセキュリティサービスの停止を禁止する"
  type        = "SERVICE_CONTROL_POLICY"
  content     = data.aws_iam_policy_document.scp_baseline.minified_json
}

resource "aws_organizations_policy" "region" {
  name        = "region"
  description = "${join(", ", local.allowed_regions)} 以外のリージョンの操作を禁止する"
  type        = "SERVICE_CONTROL_POLICY"
  content     = data.aws_iam_policy_document.scp_region.minified_json
}

resource "aws_organizations_policy_attachment" "root" {
  for_each = {
    baseline = aws_organizations_policy.baseline.id
    region   = aws_organizations_policy.region.id
  }

  policy_id = each.value
  target_id = one(aws_organizations_organization.this.roots).id
}
