# mycroblog のバージョンアップをサーバーのお知らせに載せるための認証情報と SA
# (.github/workflows/announce-upgrade.yml, scripts/announce-upgrade.py)。
# 値は {"client_id": "...", "refresh_token": "..."} の JSON で、最初の 1 回だけ手動登録する (README.md)。
# 以降はワークフローがトークンを更新するたびに新しいバージョンを追加し、古いバージョンを破棄する。

locals {
  announcer_secrets = toset([
    "announcer-rc-mycroblog-dev",
    "announcer-mycroblog-com",
  ])
}

resource "google_service_account" "upgrade_announcer" {
  account_id   = "upgrade-announcer"
  display_name = "Announce mycroblog upgrades (GitHub Actions)"

  depends_on = [google_project_service.ci]
}

# 承認なしで動かすため production environment は使わず、main ブランチからの実行に限定する。
# environment を使わないジョブの sub は `...:ref:refs/heads/main` になり、PR からは利用できない。
resource "google_service_account_iam_member" "upgrade_announcer_github" {
  service_account_id = google_service_account.upgrade_announcer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/subject/${local.github_subject_prefix}:ref:refs/heads/main"
}

resource "google_secret_manager_secret" "announcer" {
  for_each = local.announcer_secrets

  secret_id = each.key

  replication {
    auto {}
  }

  depends_on = [google_project_service.secretmanager]
}

resource "google_secret_manager_secret_iam_member" "announcer_accessor" {
  for_each = local.announcer_secrets

  secret_id = google_secret_manager_secret.announcer[each.key].id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.upgrade_announcer.member
}

# 更新したトークンの追加と、古いバージョンの一覧・破棄
resource "google_secret_manager_secret_iam_member" "announcer_version_manager" {
  for_each = local.announcer_secrets

  secret_id = google_secret_manager_secret.announcer[each.key].id
  role      = "roles/secretmanager.secretVersionManager"
  member    = google_service_account.upgrade_announcer.member
}
