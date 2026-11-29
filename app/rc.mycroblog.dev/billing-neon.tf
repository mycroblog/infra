# Neon の利用料金の取り込み。my に Neon のアダプターはないため、公式プラグイン my-billing-neon を別の Cloud Run サービスで動かし、
# サーバーから billing_sources = plugin で呼ぶ (mycroblog/plugin の plugins/my-billing-neon/README.md)。
# Neon の API には請求額がなく、プラグインは利用量にプランの料金を掛けた見積もりを返す。
#
# Cloud Run の IAM で守れない (サーバーは Google の ID トークンを送らない) ため、サービスは認証なしで公開し、
# プラグインのトークン (plugin_billing_token) で締め出す。Cloud Run が TLS を終端するので、プラグインは http:// で待ち受け、
# -behind-tls-proxy でトークンを受け付ける (0.2.0 から)。
#
# 2 つの secret は空で作られ、値は手動で登録する。サービスのリビジョンは version のない secret では起動しないため、
# 初回は secret だけを先に作って値を登録してから、残りを apply する:
#   tofu apply -target=module.mycroblog.module.secrets -target=google_secret_manager_secret.billing_neon_api_key
#   openssl rand -hex 32 | tr -d '\n' | gcloud secrets versions add my-plugin-billing-token --project=mycroblog-rc-5996 --data-file=-
#   printf '%s' '<Neon の API キー>' | gcloud secrets versions add my-billing-neon-api-key --project=mycroblog-rc-5996 --data-file=-
# トークンはサーバーも起動時にしか読まないため、変えたらサーバーとプラグインの両方に新しいリビジョンを出すこと。

locals {
  billing_neon = {
    name = "my-billing-neon"
    # イメージ。ref と同じく、リリースの digest で固定する
    image = "ghcr.io/mycroblog/my-billing-neon:0.2.0@sha256:c1651bf2550b3e7ea17b2c79747a4659885f179fefe7c60e271a4fc543e651c8"
    # mycroblog-gcp の secrets で作る、サーバーの plugin_billing_token の secret (<name>-plugin-billing-token)
    token_secret = "my-plugin-billing-token"
  }

  plugin_billing_settings = {
    plugin_billing_address = google_cloud_run_v2_service.billing_neon.uri
    # Neon の日ごとの利用量は UTC の 0 時で区切られる
    plugin_billing_location = "UTC"
    plugin_billing_provider = "Neon"
  }
}

# Neon の organization の API キー。CI の neon-api-key とは別に作り、取り込みだけに使う。
# Neon の API キーには権限の範囲がなく、organization のすべてを操作できるので、漏れたらすぐに失効させること
resource "google_secret_manager_secret" "billing_neon_api_key" {
  project   = local.project_id
  secret_id = "my-billing-neon-api-key"

  replication {
    auto {}
  }
}

resource "google_service_account" "billing_neon" {
  project      = local.project_id
  account_id   = local.billing_neon.name
  display_name = "my-billing-neon"
}

resource "google_secret_manager_secret_iam_member" "billing_neon" {
  for_each = {
    api_key = google_secret_manager_secret.billing_neon_api_key.secret_id
    token   = local.billing_neon.token_secret
  }

  project   = local.project_id
  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.billing_neon.member
}

resource "google_cloud_run_v2_service" "billing_neon" {
  project  = local.project_id
  location = local.region
  name     = local.billing_neon.name

  # 状態を持たないので、消して作り直せる
  deletion_protection = false
  # サーバーの Cloud Run は VPC を持たず、インターネット越しに呼ぶ。誰が呼べるかはトークンが決める
  ingress              = "INGRESS_TRAFFIC_ALL"
  invoker_iam_disabled = true

  template {
    service_account = google_service_account.billing_neon.email
    # 取り込みは 1 日 1 回、今月と前月の 2 回の呼び出しだけ
    max_instance_request_concurrency = 4
    timeout                          = "300s"

    scaling {
      min_instance_count = 0
      max_instance_count = 1
    }

    containers {
      image = local.billing_neon.image
      args = [
        "-address", "http://:8080",
        "-behind-tls-proxy",
        "-token-file", "/secrets/token/value",
        "-api-key-file", "/secrets/neon-api-key/value",
        "-org-id", local.neon_org_id,
        # organization には rc 以外のプロジェクトもあるため、rc の分だけを取り込む
        "-project-ids", module.db.project_id,
      ]

      ports {
        container_port = 8080
      }

      resources {
        limits = {
          cpu    = "1"
          memory = "256Mi"
        }
        cpu_idle = true
      }

      volume_mounts {
        name       = "token"
        mount_path = "/secrets/token"
      }
      volume_mounts {
        name       = "neon-api-key"
        mount_path = "/secrets/neon-api-key"
      }
    }

    volumes {
      name = "token"
      secret {
        secret = local.billing_neon.token_secret
        items {
          version = "latest"
          path    = "value"
        }
      }
    }
    volumes {
      name = "neon-api-key"
      secret {
        secret = google_secret_manager_secret.billing_neon_api_key.secret_id
        items {
          version = "latest"
          path    = "value"
        }
      }
    }
  }

  depends_on = [google_secret_manager_secret_iam_member.billing_neon]
}
