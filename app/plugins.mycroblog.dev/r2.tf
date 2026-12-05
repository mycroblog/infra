resource "cloudflare_r2_bucket" "public" {
  account_id = local.account_id
  name       = local.public_bucket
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

# mycroblog-plugins-state は mycroblog/plugin が使わなくなったので消した。
# r2.dev の設定は provider が削除できないため、state から外すだけにする (バケットと一緒に消える)
removed {
  from = cloudflare_r2_managed_domain.state

  lifecycle {
    destroy = false
  }
}

# トップページ。R2 の Custom Domain は / で index.html を返さないため、/ だけを /index.html に書き換える。
# http_request_transform の ruleset はゾーンに 1 つしか作れない。今はここだけが使っているので、
# ほかのホストで URL の書き換えが要るようになったら、この ruleset にルールを足すか service/cloudflare に移す
resource "cloudflare_ruleset" "rewrite" {
  zone_id = local.zone_id
  name    = "rewrite"
  kind    = "zone"
  phase   = "http_request_transform"

  rules = [{
    ref         = "plugins_index"
    description = "${local.host}/ -> /index.html"
    expression  = "(http.host eq \"${local.host}\" and http.request.uri.path eq \"/\")"
    action      = "rewrite"
    action_parameters = {
      uri = {
        path = {
          value = "/index.html"
        }
      }
    }
  }]
}
