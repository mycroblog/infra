# mycroblog-com アカウントのセキュリティ設定。Organization 全体の設定は service/aws にある。

# S3 のバケットやオブジェクトを誤って公開できないようにする。
# 公開する必要があるものは CloudFront 経由 (OAC) で配信する。
resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 新しく作る EBS ボリュームとスナップショットを既定で暗号化する。リージョンごとの設定
resource "aws_ebs_encryption_by_default" "ap_northeast_1" {
  region  = "ap-northeast-1"
  enabled = true
}

resource "aws_ebs_encryption_by_default" "ap_southeast_1" {
  enabled = true
}

resource "aws_ebs_encryption_by_default" "us_east_1" {
  provider = aws.us_east_1

  enabled = true
}
