# mycroblog/my
import {
  to = github_repository.my
  id = "my"
}

resource "github_repository" "my" {
  name         = "my"
  description  = "my, the mycroblog server, speaks ActivityPub and is written in Go. Start on one small machine or a scale-to-zero container with SQLite. When your community grows, move to PostgreSQL, a job queue, a stream broker and separate web and worker processes: same code, same data."
  homepage_url = "https://mycroblog.dev"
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
      status = "enabled"
    }
    secret_scanning_push_protection {
      status = "enabled"
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "github_repository_vulnerability_alerts" "my" {
  repository = github_repository.my.name
  enabled    = true
}

resource "github_repository_dependabot_security_updates" "my" {
  repository = github_repository.my.name
  enabled    = false

  depends_on = [github_repository_vulnerability_alerts.my]
}

# ruleset (protect-main) は GitHub 上で直接管理する。state からだけ外し、ruleset は消さない。
# apply が済んだらこの removed ブロックも消してよい
removed {
  from = github_repository_ruleset.my_main

  lifecycle {
    destroy = false
  }
}
