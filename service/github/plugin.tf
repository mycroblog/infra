# mycroblog/plugin
resource "github_repository" "plugin" {
  name         = "plugin"
  description  = "Official plugins of the mycroblog server: media processing with ImageMagick, libvips and FFmpeg, and billing from Neon, Google Cloud and Cloudflare"
  homepage_url = "https://plugins.mycroblog.dev"
  topics       = ["mycroblog", "plugins", "golang", "protobuf", "imagemagick", "libvips", "ffmpeg", "apt-repository"]
  visibility   = "public"

  has_issues      = true
  has_projects    = false
  has_wiki        = false
  has_discussions = false

  allow_merge_commit     = true
  allow_squash_merge     = true
  allow_rebase_merge     = true
  allow_auto_merge       = true
  allow_update_branch    = false
  delete_branch_on_merge = true

  merge_commit_title          = "MERGE_MESSAGE"
  merge_commit_message        = "PR_TITLE"
  squash_merge_commit_title   = "COMMIT_OR_PR_TITLE"
  squash_merge_commit_message = "COMMIT_MESSAGES"

  security_and_analysis {
    secret_scanning {
      status = "disabled"
    }
    secret_scanning_push_protection {
      status = "disabled"
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "github_repository_vulnerability_alerts" "plugin" {
  repository = github_repository.plugin.name
  enabled    = true
}

resource "github_repository_dependabot_security_updates" "plugin" {
  repository = github_repository.plugin.name
  enabled    = false

  depends_on = [github_repository_vulnerability_alerts.plugin]
}
