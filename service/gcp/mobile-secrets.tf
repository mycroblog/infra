# mycroblog/mobile の署名と配布に使う証明書と鍵の原本。
# GitHub の Secret は登録した後に読み出せず、.p8 は発行時に一度しかダウンロードできないため、ここに保管する。
#
# mycroblog-mobile-7316 は請求先がなく Secret Manager を使えないため、mycroblog に置く。
# 値は state に残さないよう OpenTofu では管理せず、手動で登録する。
#   ファイル: gcloud secrets versions add <secret_id> --project=mycroblog --data-file=<path>
#   文字列 (bash で実行する。シェルの履歴と末尾の改行を残さない):
#     read -rs v && printf %s "$v" | gcloud secrets versions add <secret_id> --project=mycroblog --data-file=-; unset v
# 取り出し (ファイルは --out-file を使う。標準出力ではバイナリが壊れることがある):
#   gcloud secrets versions access latest --secret=<secret_id> --project=mycroblog --out-file=<path>
#
# プロビジョニングプロファイルは Apple Developer から何度でも取得できるため、置かない。

locals {
  mobile_secrets = toset([
    # Apple Distribution の証明書と秘密鍵 (P12)
    "mobile-ios-distribution-p12",
    "mobile-ios-distribution-password",

    # APNs の認証キー (.p8)
    "mobile-apns-key",
    "mobile-apns-key-id",

    # App Store Connect の API キー (.p8)
    "mobile-asc-key",
    "mobile-asc-key-id",
    "mobile-asc-issuer-id",

    # Android のアップロード用 keystore
    "mobile-android-keystore",
    "mobile-android-key-alias",
    "mobile-android-store-password",
    "mobile-android-key-password",
  ])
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

# 読み出しは組織の管理者に許可する。ほかに読めるのは mycroblog の owner (CI の apply 用 SA を含む) だけで、
# PR から動く plan 用 SA は値を読めない
resource "google_secret_manager_secret_iam_member" "mobile" {
  for_each = local.mobile_secrets

  secret_id = google_secret_manager_secret.mobile[each.key].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "group:gcp-organization-admins@mycroblog.dev"
}
