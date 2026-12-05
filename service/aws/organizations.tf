# AWS Organizations。Organization 自体は管理アカウントの root ユーザーで作成したものを import した。
resource "aws_organizations_organization" "this" {
  feature_set = "ALL"

  # Organization 全体で使うサービスの trusted access
  aws_service_access_principals = [
    "access-analyzer.amazonaws.com",
    "cloudtrail.amazonaws.com",
    "guardduty.amazonaws.com",
    "iam.amazonaws.com",
    "sso.amazonaws.com",
  ]

  enabled_policy_types = [
    "SERVICE_CONTROL_POLICY",
  ]
}

# メンバーアカウントの root ユーザーを管理アカウントから一元管理する。
# 新しく作るメンバーアカウントには root の認証情報 (パスワード, MFA, アクセスキー) が作られず、
# root でしかできない操作は管理アカウントから特権セッションで行う。
resource "aws_iam_organizations_features" "this" {
  enabled_features = [
    "RootCredentialsManagement",
    "RootSessions",
  ]

  depends_on = [aws_organizations_organization.this]
}
