# GuardDuty。管理アカウントを委任管理者にし、メンバーアカウントは自動で有効化する。
# 自動で有効化されるのは GuardDuty のメンバーになったアカウントのみで、
# Organization に既にあるアカウントは自動ではメンバーにならないため、aws_guardduty_member で追加する。
# 使えるリージョン (local.allowed_regions) ごとに有効化する。
locals {
  guardduty_members = {
    mycroblog_com = {
      id    = aws_organizations_account.mycroblog_com.id
      email = aws_organizations_account.mycroblog_com.email
    }
  }
}
# 保護プラン (S3, EKS, Malware Protection など) は既定のまま。
resource "aws_guardduty_detector" "ap_northeast_1" {
  enable                       = true
  finding_publishing_frequency = "FIFTEEN_MINUTES"
}

resource "aws_guardduty_organization_admin_account" "ap_northeast_1" {
  admin_account_id = local.management_account_id

  depends_on = [aws_organizations_organization.this, aws_guardduty_detector.ap_northeast_1]
}

resource "aws_guardduty_organization_configuration" "ap_northeast_1" {
  detector_id                      = aws_guardduty_detector.ap_northeast_1.id
  auto_enable_organization_members = "ALL"

  depends_on = [aws_guardduty_organization_admin_account.ap_northeast_1]
}

resource "aws_guardduty_member" "ap_northeast_1" {
  for_each = local.guardduty_members

  detector_id = aws_guardduty_detector.ap_northeast_1.id
  account_id  = each.value.id
  email       = each.value.email
  # Organization のアカウントなので招待は不要
  invite = false

  # Organization のメンバーは API が email を返さず invite も true になるため、差分 (作り直し) が出続けないよう無視する
  lifecycle {
    ignore_changes = [email, invite]
  }

  depends_on = [aws_guardduty_organization_configuration.ap_northeast_1]
}

resource "aws_guardduty_detector" "us_east_1" {
  provider = aws.us_east_1

  enable                       = true
  finding_publishing_frequency = "FIFTEEN_MINUTES"
}

resource "aws_guardduty_organization_admin_account" "us_east_1" {
  provider = aws.us_east_1

  admin_account_id = local.management_account_id

  depends_on = [aws_organizations_organization.this, aws_guardduty_detector.us_east_1]
}

resource "aws_guardduty_organization_configuration" "us_east_1" {
  provider = aws.us_east_1

  detector_id                      = aws_guardduty_detector.us_east_1.id
  auto_enable_organization_members = "ALL"

  depends_on = [aws_guardduty_organization_admin_account.us_east_1]
}

resource "aws_guardduty_member" "us_east_1" {
  provider = aws.us_east_1
  for_each = local.guardduty_members

  detector_id = aws_guardduty_detector.us_east_1.id
  account_id  = each.value.id
  email       = each.value.email
  invite      = false

  lifecycle {
    ignore_changes = [email, invite]
  }

  depends_on = [aws_guardduty_organization_configuration.us_east_1]
}

resource "aws_guardduty_detector" "ap_southeast_1" {
  provider = aws.ap_southeast_1

  enable                       = true
  finding_publishing_frequency = "FIFTEEN_MINUTES"
}

resource "aws_guardduty_organization_admin_account" "ap_southeast_1" {
  provider = aws.ap_southeast_1

  admin_account_id = local.management_account_id

  depends_on = [aws_organizations_organization.this, aws_guardduty_detector.ap_southeast_1]
}

resource "aws_guardduty_organization_configuration" "ap_southeast_1" {
  provider = aws.ap_southeast_1

  detector_id                      = aws_guardduty_detector.ap_southeast_1.id
  auto_enable_organization_members = "ALL"

  depends_on = [aws_guardduty_organization_admin_account.ap_southeast_1]
}

resource "aws_guardduty_member" "ap_southeast_1" {
  provider = aws.ap_southeast_1
  for_each = local.guardduty_members

  detector_id = aws_guardduty_detector.ap_southeast_1.id
  account_id  = each.value.id
  email       = each.value.email
  invite      = false

  lifecycle {
    ignore_changes = [email, invite]
  }

  depends_on = [aws_guardduty_organization_configuration.ap_southeast_1]
}
