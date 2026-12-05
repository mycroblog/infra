# GuardDuty。管理アカウントを委任管理者にし、メンバーアカウントは自動で有効化する。
# 使えるリージョン (local.allowed_regions) ごとに有効化する。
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
