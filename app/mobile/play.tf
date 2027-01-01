# mycroblog/mobile の Beta ワークフローが Google Play にアップロードするための SA。
# distribution.tf と同じく GitHub Actions の OIDC で借用するため、鍵は発行しない。
#
# Google Play での権限は IAM ではなく Play Console の「ユーザーと権限」で付ける (README.md)。

resource "google_service_account" "play_upload" {
  account_id   = "play-upload"
  display_name = "Google Play upload (GitHub Actions)"
}

resource "google_service_account_iam_member" "play_upload_github" {
  service_account_id = google_service_account.play_upload.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/subject/${local.github_subject_prefix}:environment:beta-android"
}

resource "github_actions_environment_variable" "play_service_account" {
  repository    = local.github_repository
  environment   = "beta-android"
  variable_name = "PLAY_SERVICE_ACCOUNT"
  value         = google_service_account.play_upload.email
}
