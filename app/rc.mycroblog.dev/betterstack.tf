# severity が page のアラート (モジュールが CRITICAL で作るもの) だけ、Better Stack に Incident を作る。アラートが閉じたら解決済みにする。
# Cloud Monitoring → Pub/Sub の通知チャネル (モジュールの monitoring.page_notification_channels) → Eventarc → Workflows → Better Stack の API。
# Better Stack の Google Monitoring 連携は Free プランでは作れない (403) ため、Incident の API を呼ぶ。
# Discord (discord.tf) とは経路を分け、片方の失敗がもう片方に影響しないようにしている。
# 死活監視とステータスページは app/status.mycroblog.dev にある。サイトが落ちると、そちらの監視と MyTargetDown の両方で Incident ができうる。

# Better Stack の API トークン。値は state に残さないよう OpenTofu では管理せず、手動で登録する:
#   gcloud secrets versions add my-betterstack-api-token --data-file=- --project=mycroblog-rc-5996
# 登録するまでは、page のアラートのたびにワークフローが失敗する (メールと Discord には届く)
resource "google_secret_manager_secret" "betterstack_api_token" {
  secret_id = "my-betterstack-api-token"

  replication {
    auto {}
  }
}

resource "google_pubsub_topic" "betterstack_incidents" {
  name = "my-betterstack-incidents"
}

# Cloud Monitoring の通知用のサービスエージェントがトピックに publish する
resource "google_pubsub_topic_iam_member" "betterstack_incidents_monitoring" {
  topic  = google_pubsub_topic.betterstack_incidents.id
  role   = "roles/pubsub.publisher"
  member = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-monitoring-notification.iam.gserviceaccount.com"
}

resource "google_monitoring_notification_channel" "betterstack" {
  display_name = "Better Stack (page)"
  type         = "pubsub"

  labels = {
    topic = google_pubsub_topic.betterstack_incidents.id
  }

  depends_on = [google_pubsub_topic_iam_member.betterstack_incidents_monitoring]
}

# ワークフローを実行する SA。API トークンの読み取りだけを許す
resource "google_service_account" "betterstack_incidents_workflow" {
  account_id   = "my-betterstack-workflow"
  display_name = "Better Stack incidents (workflow)"
}

resource "google_secret_manager_secret_iam_member" "betterstack_api_token" {
  secret_id = google_secret_manager_secret.betterstack_api_token.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.betterstack_incidents_workflow.member
}

resource "google_workflows_workflow" "betterstack_incidents" {
  name            = "my-betterstack-incidents"
  region          = local.region
  service_account = google_service_account.betterstack_incidents_workflow.email
  call_log_level  = "LOG_ERRORS_ONLY"
  source_contents = file("${path.module}/betterstack-incidents/workflow.yaml")

  user_env_vars = {
    HOST            = local.host
    SECRET_ID       = google_secret_manager_secret.betterstack_api_token.secret_id
    REQUESTER_EMAIL = "ops@mycroblog.dev"
  }

  deletion_protection = false

  depends_on = [google_secret_manager_secret_iam_member.betterstack_api_token]
}

# Eventarc がワークフローを起動するときの SA
resource "google_service_account" "betterstack_incidents_trigger" {
  account_id   = "my-betterstack-trigger"
  display_name = "Better Stack incidents (Eventarc trigger)"
}

resource "google_project_iam_member" "betterstack_incidents_trigger" {
  for_each = toset(["roles/workflows.invoker", "roles/eventarc.eventReceiver"])

  project = local.project_id
  role    = each.value
  member  = google_service_account.betterstack_incidents_trigger.member
}

resource "google_eventarc_trigger" "betterstack_incidents" {
  name            = "my-betterstack-incidents"
  location        = local.region
  service_account = google_service_account.betterstack_incidents_trigger.email

  matching_criteria {
    attribute = "type"
    value     = "google.cloud.pubsub.topic.v1.messagePublished"
  }

  transport {
    pubsub {
      topic = google_pubsub_topic.betterstack_incidents.id
    }
  }

  destination {
    workflow = google_workflows_workflow.betterstack_incidents.id
  }

  depends_on = [google_project_iam_member.betterstack_incidents_trigger]
}
