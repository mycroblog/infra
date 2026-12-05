# themes.mycroblog.dev を Worker に紐づける。DNS レコードと証明書は Cloudflare が作る。
# Custom Domain は Worker がないと作れないため、mycroblog/theme の最初のデプロイの後に足した。
# Worker を作り直す (名前を変える) ときは、先にここを変えること。
resource "cloudflare_workers_custom_domain" "catalog" {
  account_id = local.account_id
  zone_id    = local.zone_id
  hostname   = local.host
  service    = local.worker
}
