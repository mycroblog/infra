# ベータ版のテストの申し込み (mycroblog/mobile の docs/adr/0014-beta-testers.md)。
# サイトのフォームが申し込みを D1 に書き、管理ページ (testers/。Cloudflare Workers の mobile-testers) で承認した人だけを
# TestFlight か Firebase App Distribution に招待する。どちらの Worker も mycroblog/mobile の Site ワークフローがデプロイする (site.tf)。
# データベースの表は mycroblog/mobile のマイグレーションが作る

locals {
  # 申し込みを承認できる人。Organization の owner だけにする
  testers_deciders = [
    for m in yamldecode(file("${path.module}/../../members.yaml")).members : m.google_account if m.github_role == "admin"
  ]
}

resource "cloudflare_d1_database" "testers" {
  account_id            = local.cloudflare_account_id
  name                  = "mobile-testers"
  primary_location_hint = "apac"

  # 既定と同じ値。書かないと、変更がなくても plan に毎回差分が出る
  read_replication = {
    mode = "disabled"
  }

  # 判断を待っている申し込みは、消すと取り戻せない
  lifecycle {
    prevent_destroy = true
  }
}

# 管理ページのログイン。Worker も Access の署名を検証し、下の AUD と合わないものを断る
resource "cloudflare_zero_trust_access_policy" "testers" {
  account_id = local.cloudflare_account_id
  name       = "mobile-testers deciders"
  decision   = "allow"
  include    = [for address in local.testers_deciders : { email = { email = address } }]
}

resource "cloudflare_zero_trust_access_application" "testers" {
  account_id           = local.cloudflare_account_id
  name                 = "mobile-testers"
  type                 = "self_hosted"
  domain               = "testers.mycroblog.dev"
  session_duration     = "24h"
  app_launcher_visible = false

  policies = [{
    id         = cloudflare_zero_trust_access_policy.testers.id
    precedence = 1
  }]
}

# 管理ページがテスターを Firebase のグループに入れるための SA。
# 鍵は state に残さないよう OpenTofu では管理せず、Secret Manager に手動で登録する (README.md)
resource "google_service_account" "testers" {
  account_id   = "tester-invitations"
  display_name = "Tester invitations (Cloudflare Workers)"
}

# firebaseappdistro.admin はビルドの配布と削除もできるため、テスターとグループだけのロールを作る
resource "google_project_iam_custom_role" "testers" {
  role_id = "testerInvitations"
  title   = "Tester invitations"
  permissions = [
    "firebaseappdistro.groups.list",
    "firebaseappdistro.groups.update",
    "firebaseappdistro.testers.list",
    "firebaseappdistro.testers.update",
  ]
}

resource "google_project_iam_member" "testers" {
  project = local.project_id
  role    = google_project_iam_custom_role.testers.id
  member  = google_service_account.testers.member
}

# mycroblog/mobile の testers/wrangler.jsonc の ACCESS_AUD に入れる値。秘密情報ではない
output "testers_access_aud" {
  value = cloudflare_zero_trust_access_application.testers.aud
}
