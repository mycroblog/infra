resource "google_firebase_project" "this" {
  provider = google-beta
}

resource "google_firebase_android_app" "this" {
  provider = google-beta

  display_name = "mycroblog"
  package_name = local.package_name

  # app_id は配布済みのアプリに埋め込まれるため、削除できなくしておく
  deletion_policy = "PREVENT"

  depends_on = [google_firebase_project.this]
}

resource "google_firebase_apple_app" "this" {
  provider = google-beta

  display_name = "mycroblog"
  bundle_id    = local.bundle_id
  app_store_id = "6850161020"
  team_id      = "WWCT3WSFQR" # mycroblog/mobile の app/ios/project.yml の DEVELOPMENT_TEAM

  deletion_policy = "PREVENT"

  depends_on = [google_firebase_project.this]
}

data "google_firebase_android_app_config" "this" {
  provider = google-beta

  app_id = google_firebase_android_app.this.app_id
}

locals {
  google_services = jsondecode(base64decode(data.google_firebase_android_app_config.this.config_file_contents))
  google_services_client = one([
    for c in local.google_services.client : c
    if c.client_info.android_client_info.package_name == local.package_name
  ])
}

locals {
  # Android アプリが読む設定。mycroblog/mobile の app/and/app/src/main/res/values/firebase_local.xml に置く。
  # アプリに入れて配る値なので秘密ではないが、API キーを公開の CI のログに出さないよう sensitive にする。
  firebase_local_xml = sensitive(<<-XML
    <?xml version="1.0" encoding="utf-8"?>
    <resources>
        <string name="google_app_id" translatable="false">${local.google_services_client.client_info.mobilesdk_app_id}</string>
        <string name="google_api_key" translatable="false">${local.google_services_client.api_key[0].current_key}</string>
        <string name="project_id" translatable="false">${local.google_services.project_info.project_id}</string>
        <string name="gcm_defaultSenderId" translatable="false">${local.google_services.project_info.project_number}</string>
    </resources>
  XML
  )
}

data "google_firebase_apple_app_config" "this" {
  provider = google-beta

  app_id = google_firebase_apple_app.this.app_id
}

locals {
  # iOS アプリがクラッシュの記録 (Crashlytics) を送るときに使う API キー。設定は plist で返り、OpenTofu には plist を読む関数がない。
  # firebase_local_xml と同じく秘密ではないが、plan のログに出さないよう sensitive にする。
  firebase_apple_api_key = sensitive(one(regex(
    "<key>API_KEY</key>\\s*<string>([^<]+)</string>",
    base64decode(data.google_firebase_apple_app_config.this.config_file_contents),
  )))
}

output "firebase_local_xml" {
  sensitive = true
  value     = local.firebase_local_xml
}
