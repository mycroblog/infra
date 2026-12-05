# スクリーンショットの置き場所。Worker がバインディング (SHOTS) で直接読むので、公開しない
resource "cloudflare_r2_bucket" "shots" {
  account_id = local.account_id
  name       = local.bucket
  location   = "apac"
}

# r2.dev の公開 URL は新しいバケットでは無効だが、ダッシュボードから有効にされても plan で気づけるよう明示しておく
resource "cloudflare_r2_managed_domain" "shots" {
  account_id  = local.account_id
  bucket_name = cloudflare_r2_bucket.shots.name
  enabled     = false
}
