# GitHub のリポジトリの Webhook を、channels.tf のリポジトリごとのチャンネルに流す。
# Discord の Webhook URL の末尾に /github を付けると、GitHub の Webhook のペイロードをそのまま受け付ける。
#
# Webhook URL はトークンを含むため、公開しないこと。
# discord_webhook の url は provider が sensitive にしていないため使わず、sensitive な token から組み立てる。
# Webhook を作り直すときは plan に古い url が出るため、workflow で plan / apply の出力から URL のトークンを伏せている。

locals {
  # Discord の /github が受け付けるイベント。受け付けないイベントを送ると配信が失敗する。
  # ブランチやタグの作成・削除 (create, delete)、push、PR のコメント (issue_comment, pull_request_review_comment) は
  # 数が多く邪魔なため送らない。issue_comment は Issue と PR のコメントを分けられないため、Issue のコメントも送らない
  github_webhook_events = [
    "commit_comment",
    "fork",
    "issues",
    "pull_request",
    "pull_request_review",
    "release",
    "watch",
  ]
}

resource "discord_webhook" "github" {
  for_each = discord_text_channel.github

  channel_id = each.value.id
  name       = "GitHub"
}

resource "github_repository_webhook" "discord" {
  for_each = discord_webhook.github

  repository = each.key
  events     = local.github_webhook_events

  configuration {
    url          = "https://discord.com/api/webhooks/${each.value.id}/${each.value.token}/github"
    content_type = "json"
    insecure_ssl = false
  }
}
