# AWS Organizations。Organization 自体は管理アカウントの root ユーザーで作成したものを import している。
resource "aws_organizations_organization" "this" {
  feature_set = "ALL"

  aws_service_access_principals = [
    "sso.amazonaws.com",
  ]

  enabled_policy_types = [
    "SERVICE_CONTROL_POLICY",
  ]
}

import {
  to = aws_organizations_organization.this
  id = "o-s8cubh79xc"
}
