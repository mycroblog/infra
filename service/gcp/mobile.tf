# mycroblog/mobile (dev.mycroblog.app) の Firebase 用のプロジェクト。中身は app/mobile で管理する。
#
# Firebase で使うのは無料の Cloud Messaging、App Distribution、Crashlytics だけなので、請求先アカウントは紐付けない (Spark プラン)。
# 作成に必要な CI の SA の権限は rc.tf のものと同じ。

locals {
  mobile_project_id = "mycroblog-mobile-7316"

  mobile_services = [
    "androidpublisher.googleapis.com", # Google Play へのアップロード
    "cloudresourcemanager.googleapis.com",
    "fcm.googleapis.com",
    "fcmregistrations.googleapis.com", # 端末の登録トークンの発行
    "firebase.googleapis.com",
    "firebaseappdistribution.googleapis.com", # ベータ版の配布
    "firebaseinstallations.googleapis.com",   # 端末の登録トークンの発行
    "iam.googleapis.com",
    "iamcredentials.googleapis.com", # mycroblog/mobile の CI による SA の借用
    "serviceusage.googleapis.com",
    "sts.googleapis.com", # mycroblog/mobile の CI の OIDC トークンの交換
  ]
}

# app/mobile の Firebase Management API の呼び出しは、CI の SA がある mycroblog の割り当てで行われる (rc_management と同じ)
resource "google_project_service" "mobile_management" {
  service            = "firebase.googleapis.com"
  disable_on_destroy = false
}

resource "google_project" "mobile" {
  project_id = local.mobile_project_id
  name       = "mycroblog-mobile"
  org_id     = local.organization_id

  # 配布済みのアプリに Sender ID (プロジェクト番号) が埋め込まれるため、削除できなくしておく
  deletion_policy = "PREVENT"
}

resource "google_project_service" "mobile" {
  for_each = toset(local.mobile_services)

  project            = google_project.mobile.project_id
  service            = each.value
  disable_on_destroy = false
}

# 組織では iam.managed.disableServiceAccountKeyCreation で SA の鍵の発行を禁止している。
# しかし通知の中継サーバー (Cloudflare Workers) は、FCM に送信するために SA push-relay の鍵を使う (app/mobile/relay.tf)。
# テスターの管理ページ (同じく Workers) も、Firebase のグループに招待するために SA tester-invitations の鍵を使う (app/mobile/testers.tf)。
# これらの鍵を発行できるように、mobile プロジェクトでだけ制約を解除する。
resource "google_org_policy_policy" "mobile_service_account_key_creation" {
  name   = "projects/${google_project.mobile.project_id}/policies/iam.managed.disableServiceAccountKeyCreation"
  parent = "projects/${google_project.mobile.project_id}"

  spec {
    rules {
      enforce = "FALSE"
    }
  }

  depends_on = [google_project_service.rc_management]
}

# app/mobile も CI の plan / apply 用 SA で実行するため、mycroblog と同じロールを付与する
resource "google_project_iam_member" "mobile_tofu_plan" {
  for_each = toset(local.tofu_plan_roles)

  project = google_project.mobile.project_id
  role    = each.value
  member  = google_service_account.tofu_plan.member
}

resource "google_project_iam_member" "mobile_tofu_apply" {
  for_each = toset(local.tofu_apply_roles)

  project = google_project.mobile.project_id
  role    = each.value
  member  = google_service_account.tofu_apply.member
}

# 人による運用 (Firebase コンソールの閲覧、鍵の発行、障害対応) は組織の管理者が行う
resource "google_project_iam_member" "mobile_operators" {
  project = google_project.mobile.project_id
  role    = "roles/owner"
  member  = "group:gcp-organization-admins@mycroblog.dev"
}

output "mobile_project_id" {
  value = google_project.mobile.project_id
}
