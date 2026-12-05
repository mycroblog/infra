# 管理アカウントのセキュリティ設定。
# メンバーアカウントの同様の設定は、アカウントごとのモジュールで行う。

# 外部 (Organization の外) からアクセスできるリソースを検出する
resource "aws_accessanalyzer_analyzer" "organization" {
  analyzer_name = "organization"
  type          = "ORGANIZATION"

  depends_on = [aws_organizations_organization.this]
}

# S3 のバケットやオブジェクトを誤って公開できないようにする
resource "aws_s3_account_public_access_block" "management" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
