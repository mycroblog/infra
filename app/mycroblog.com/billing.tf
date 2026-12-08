# 利用料金の取り込み (billing_sources = aws,cloudflare、mycroblog.tf の settings)。mycroblog/my の docs/operations/billing-import.md を参照。
#
# AWS: Cost Explorer の API は 1 リクエスト $0.01 で、サーバーが 1 日 4 回、月 120 回 ($1.20) までに抑える。
# mycroblog-aws の billing section は billing_sources を aws に固定し、settings で cloudflare を足せないため使わず、
# その section が付ける ce:GetCostAndUsage をここでタスクのロール (my-task) に付ける。
#
# Cloudflare: mycroblog のアカウント (service/cloudflare) の従量課金 (R2, Workers, D1 など) を製品ごとに取り込む。
# アカウントは rc や plugins/themes などと共有のため、mycroblog.com 以外の分も入る。
# Pro や Workers Paid などの固定料金、税、クレジットは含まれないため、要るなら管理画面の費用に手で足す。
# トークンは Billing Read だけを持つ専用のものをここで作り、モジュールが作る secret (my-billing-cloudflare-api-token) に書き込む。
# 値は state に入る (state は Cloud KMS で暗号化している)。作り直すには -replace で apply し、タスクを入れ替える (サーバーは起動時にしか読まない)。
#
# タスクは version のない secret では起動しないため、初回は secret を先に作って値を書き込んでから、残りを apply する:
#   tofu apply -target=module.mycroblog.module.secrets
#   tofu apply -target=aws_secretsmanager_secret_version.billing_cloudflare_api_token

locals {
  cloudflare_account_id = "994aaaf195ab62477609d5dd730e0b8f" # mycroblog
}

resource "aws_iam_role_policy" "billing_cost_explorer" {
  name = "billing-cost-explorer"
  role = "my-task" # mycroblog-aws の app-aws-ecs が作るタスクのロール (<name>-task)

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "ce:GetCostAndUsage", Resource = "*" }]
  })
}

data "cloudflare_account_api_token_permission_groups_list" "billing_read" {
  account_id = local.cloudflare_account_id
  name       = "Billing Read"
}

resource "cloudflare_account_token" "billing" {
  account_id = local.cloudflare_account_id
  name       = "mycroblog.com billing import"

  policies = [{
    effect            = "allow"
    permission_groups = [{ id = one(data.cloudflare_account_api_token_permission_groups_list.billing_read.result).id }]
    resources         = jsonencode({ "com.cloudflare.api.account.${local.cloudflare_account_id}" = "*" })
  }]
}

# write-only のため、トークンを作り直したら secret_string_wo_version を上げる
resource "aws_secretsmanager_secret_version" "billing_cloudflare_api_token" {
  secret_id                = "my-billing-cloudflare-api-token"
  secret_string_wo         = cloudflare_account_token.billing.value
  secret_string_wo_version = 1
}
