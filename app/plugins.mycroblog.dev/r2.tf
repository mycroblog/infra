resource "cloudflare_r2_bucket" "public" {
  account_id = local.account_id
  name       = local.public_bucket
  location   = "apac"
}

resource "cloudflare_r2_bucket" "state" {
  account_id = local.account_id
  name       = local.state_bucket
  location   = "apac"
}

# 公開は Custom Domain だけにする。Cloudflare のキャッシュが効くのは Custom Domain 経由だけで、
# r2.dev の URL はキャッシュされずレート制限もかかる。DNS レコードと証明書は Cloudflare が作る。
resource "cloudflare_r2_custom_domain" "public" {
  account_id  = local.account_id
  zone_id     = local.zone_id
  bucket_name = cloudflare_r2_bucket.public.name
  domain      = local.host
  enabled     = true
  min_tls     = "1.2"
}

# r2.dev の公開 URL は新しいバケットでは無効だが、ダッシュボードから有効にされても plan で気づけるよう明示しておく
resource "cloudflare_r2_managed_domain" "public" {
  account_id  = local.account_id
  bucket_name = cloudflare_r2_bucket.public.name
  enabled     = false
}

resource "cloudflare_r2_managed_domain" "state" {
  account_id  = local.account_id
  bucket_name = cloudflare_r2_bucket.state.name
  enabled     = false
}
