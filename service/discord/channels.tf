# GitHub のリポジトリごとの通知チャンネル
locals {
  github_repositories = ["my", "infra", "theme", "plugin", "schemycro", "mobile", "relay", "auth-action", "script-action"]
}

resource "discord_category_channel" "github" {
  server_id = local.server_id
  name      = "GitHub 🐙"
  position  = 0
}

resource "discord_text_channel" "github" {
  for_each = toset(local.github_repositories)

  server_id = local.server_id
  name      = "github-${each.key}"
  category  = discord_category_channel.github.id
  topic     = "mycroblog/${each.key} の GitHub 通知"
  position  = index(local.github_repositories, each.key)
}

# サーバー (インスタンス) ごとのアラートチャンネル
locals {
  servers = ["mycroblog.com", "rc.mycroblog.dev"]
}

resource "discord_category_channel" "servers" {
  server_id = local.server_id
  name      = "Servers 🖥"
  position  = 1
}

resource "discord_text_channel" "servers" {
  for_each = toset(local.servers)

  server_id = local.server_id
  # チャンネル名には "." を使えない (Discord が取り除く) ため "-" に置き換える
  name     = replace(each.key, ".", "-")
  category = discord_category_channel.servers.id
  topic    = "${each.key} のシステムアラート"
  position = index(local.servers, each.key)
}
