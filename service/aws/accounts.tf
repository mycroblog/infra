# Organization のメンバーアカウント。mycroblog-com は mycroblog.com の本番を置く。
# root のメールアドレスは members.yaml のメーリングリスト (aws-<name>@mycroblog.dev) にする。
# root の認証情報は作られない (organizations.tf の aws_iam_organizations_features)。
# アカウントの閉鎖は取り消しが難しいため、destroy できないようにしている。
locals {
  accounts = {
    mycroblog_com = "aws-mycroblog-com"
  }
}

resource "aws_organizations_account" "mycroblog_com" {
  name                       = "mycroblog-com"
  email                      = "${local.accounts.mycroblog_com}@mycroblog.dev"
  iam_user_access_to_billing = "ALLOW"
  close_on_deletion          = false

  lifecycle {
    prevent_destroy = true
    # 作成時にのみ使われ、API から読み取れないため
    ignore_changes = [role_name]

    precondition {
      condition     = contains(local.directory.lists, local.accounts.mycroblog_com)
      error_message = "members.yaml の lists に root のメールアドレスとなるリストがありません。"
    }
  }

  depends_on = [aws_iam_organizations_features.this]
}
