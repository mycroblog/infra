# アラートを Discord の #rc-mycroblog-dev (service/discord/channels.tf) にも流す。
# Cloud Monitoring → Pub/Sub の通知チャネル (モジュールの monitoring.notification_channels) → Eventarc → Workflows → Discord の Webhook。
# Cloud Monitoring の Webhook 通知チャネルは Discord が受け付けない形式で送るため、Workflows で中継する。
# Workflows はビルドもイメージも要らず、アラートの頻度なら無料枠に収まる。
# Eventarc と Workflows の API は service/gcp/rc.tf で有効にしている。

locals {
  # #rc-mycroblog-dev。discord_channel は ID でしか引けないため直接書く
  discord_alert_channel_id = "1579485169927323749"
}

data "google_project" "this" {}

# Webhook URL はトークンを含むため、url ではなく sensitive な token から組み立てる (service/discord/github.tf と同じ)
resource "discord_webhook" "alerts" {
  channel_id = local.discord_alert_channel_id
  name       = "rc.mycroblog.dev"
}

resource "google_pubsub_topic" "discord_alerts" {
  name = "my-discord-alerts"
}

# Cloud Monitoring の通知用のサービスエージェントがトピックに publish する
resource "google_pubsub_topic_iam_member" "discord_alerts_monitoring" {
  topic  = google_pubsub_topic.discord_alerts.id
  role   = "roles/pubsub.publisher"
  member = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-monitoring-notification.iam.gserviceaccount.com"
}

resource "google_monitoring_notification_channel" "discord" {
  display_name = "Discord #rc-mycroblog-dev"
  type         = "pubsub"

  labels = {
    topic = google_pubsub_topic.discord_alerts.id
  }

  depends_on = [google_pubsub_topic_iam_member.discord_alerts_monitoring]
}

# ワークフローを実行する SA。外部への HTTP しかしないため権限は付けない
resource "google_service_account" "discord_alerts_workflow" {
  account_id   = "my-discord-alerts-workflow"
  display_name = "Discord alerts (workflow)"
}

resource "google_workflows_workflow" "discord_alerts" {
  name            = "my-discord-alerts"
  region          = local.region
  service_account = google_service_account.discord_alerts_workflow.email
  call_log_level  = "LOG_ERRORS_ONLY"
  source_contents = file("${path.module}/discord-alerts/workflow.yaml")

  user_env_vars = {
    DISCORD_WEBHOOK_URL = "https://discord.com/api/webhooks/${discord_webhook.alerts.id}/${discord_webhook.alerts.token}"
  }

  deletion_protection = false
}

# Eventarc がワークフローを起動するときの SA
resource "google_service_account" "discord_alerts_trigger" {
  account_id   = "my-discord-alerts-trigger"
  display_name = "Discord alerts (Eventarc trigger)"
}

resource "google_project_iam_member" "discord_alerts_trigger" {
  for_each = toset(["roles/workflows.invoker", "roles/eventarc.eventReceiver"])

  project = local.project_id
  role    = each.value
  member  = google_service_account.discord_alerts_trigger.member
}

resource "google_eventarc_trigger" "discord_alerts" {
  name            = "my-discord-alerts"
  location        = local.region
  service_account = google_service_account.discord_alerts_trigger.email

  matching_criteria {
    attribute = "type"
    value     = "google.cloud.pubsub.topic.v1.messagePublished"
  }

  transport {
    pubsub {
      topic = google_pubsub_topic.discord_alerts.id
    }
  }

  destination {
    workflow = google_workflows_workflow.discord_alerts.id
  }

  depends_on = [google_project_iam_member.discord_alerts_trigger]
}
