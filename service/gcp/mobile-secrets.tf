# mycroblog/mobile の署名と配布、通知の中継サーバーに使う証明書と鍵、テスターを招待する鍵、審査の連絡先。原本の保管と、Beta、Relay、Site、Announce のワークフローからの読み出しに使う。
# GitHub の Secret は登録した後に読み出せず、.p8 は発行時に一度しかダウンロードできないため、ここに置く。
#
# mycroblog-mobile-7316 は請求先がなく Secret Manager を使えないため、mycroblog に置く。
# 値は state に残さないよう OpenTofu では管理せず、手動で登録する。
#   ファイル: gcloud secrets versions add <secret_id> --project=mycroblog --data-file=<path>
#   文字列 (bash で実行する。シェルの履歴と末尾の改行を残さない):
#     read -rs v && printf %s "$v" | gcloud secrets versions add <secret_id> --project=mycroblog --data-file=-; unset v
# 取り出し (ファイルは --out-file を使う。標準出力ではバイナリが壊れることがある):
#   gcloud secrets versions access latest --secret=<secret_id> --project=mycroblog --out-file=<path>

locals {
  # Secret と、それを読む mycroblog/mobile の Environment
  mobile_secrets = {
    # Apple Distribution の証明書と秘密鍵 (P12)
    "mobile-ios-distribution-p12"      = "beta-ios"
    "mobile-ios-distribution-password" = "beta-ios"

    # プロビジョニングプロファイル。Firebase App Distribution には Ad Hoc、TestFlight には App Store のものを使う
    "mobile-ios-adhoc-app-profile"             = "beta-ios"
    "mobile-ios-adhoc-share-profile"           = "beta-ios"
    "mobile-ios-adhoc-notification-profile"    = "beta-ios"
    "mobile-ios-appstore-app-profile"          = "beta-ios"
    "mobile-ios-appstore-share-profile"        = "beta-ios"
    "mobile-ios-appstore-notification-profile" = "beta-ios"

    # App Store Connect の API キー (.p8)
    "mobile-asc-key"       = "beta-ios"
    "mobile-asc-key-id"    = "beta-ios"
    "mobile-asc-issuer-id" = "beta-ios"

    # Apple の審査担当者に渡す連絡先と、審査用アカウント ios-reviewer@mycroblog.dev のパスワード
    "mobile-ios-review-first-name" = "beta-ios"
    "mobile-ios-review-last-name"  = "beta-ios"
    "mobile-ios-review-phone"      = "beta-ios"
    "mobile-ios-review-password"   = "beta-ios"

    # 中継サーバーが使う鍵。APNs の認証キー (.p8) と、FCM に送信する SA push-relay の JSON の鍵 (app/mobile/README.md)
    "mobile-apns-key"            = "relay"
    "mobile-apns-key-id"         = "relay"
    "mobile-fcm-service-account" = "relay"

    # Android のアップロード用 keystore
    "mobile-android-keystore"       = "beta-android"
    "mobile-android-key-alias"      = "beta-android"
    "mobile-android-store-password" = "beta-android"
    "mobile-android-key-password"   = "beta-android"

    # テスターの管理ページ (app/mobile/testers.tf) が使う鍵。App Store Connect の App Manager のキー (.p8) と、
    # SA tester-invitations の JSON の鍵。Issuer ID は mobile-asc-issuer-id と同じ
    "mobile-testers-asc-key"                  = "site"
    "mobile-testers-asc-key-id"               = "site"
    "mobile-testers-firebase-service-account" = "site"
  }

  # app/mobile/distribution.tf の Workload Identity のプール。sub の形式もそちらを参照
  mobile_github_subject_prefix = "principal://iam.googleapis.com/projects/${google_project.mobile.number}/locations/global/workloadIdentityPools/github/subject/repo:mycroblog@346242925/mobile@1473348515"
}

resource "google_secret_manager_secret" "mobile" {
  for_each = local.mobile_secrets

  secret_id = each.key

  replication {
    auto {}
  }

  # 原本なので、消すと取り戻せないものがある
  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.secretmanager]
}

# 組織の管理者と、下の Environment のほかに読めるのは、mycroblog の owner (CI の apply 用 SA を含む) だけ。
# PR から動く plan 用 SA は値を読めない
resource "google_secret_manager_secret_iam_member" "mobile" {
  for_each = local.mobile_secrets

  secret_id = google_secret_manager_secret.mobile[each.key].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "group:gcp-organization-admins@mycroblog.dev"
}

# Beta、Relay、Site のワークフローのジョブが、自分の Environment の分だけを読めるようにする。
# OIDC の ID に直接付けるため、SA の借用も鍵も要らない
resource "google_secret_manager_secret_iam_member" "mobile_beta" {
  for_each = local.mobile_secrets

  secret_id = google_secret_manager_secret.mobile[each.key].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "${local.mobile_github_subject_prefix}:environment:${each.value}"
}

# Issuer ID はチームに 1 つなので、Beta と同じ Secret を Site のワークフローからも読む
resource "google_secret_manager_secret_iam_member" "mobile_site_asc_issuer_id" {
  secret_id = google_secret_manager_secret.mobile["mobile-asc-issuer-id"].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "${local.mobile_github_subject_prefix}:environment:site"
}

# Announce のワークフロー (app/mobile/announce.tf) は、審査の状態を読むために Beta と同じキーを使う
resource "google_secret_manager_secret_iam_member" "mobile_announce_asc" {
  for_each = toset(["mobile-asc-key", "mobile-asc-key-id", "mobile-asc-issuer-id"])

  secret_id = google_secret_manager_secret.mobile[each.key].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "${local.mobile_github_subject_prefix}:environment:announce"
}
