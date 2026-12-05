# 管理アカウント (Organization 全体) の月額予算。超過と予測超過を aws-administrator@ に通知する。
locals {
  budget_notifications = [
    { type = "ACTUAL", threshold = 85 },
    { type = "ACTUAL", threshold = 100 },
    { type = "FORECASTED", threshold = 100 },
  ]
}

resource "aws_budgets_budget" "monthly" {
  name         = "monthly"
  budget_type  = "COST"
  limit_amount = "100.0"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"
  metrics      = ["UnblendedCost"]

  # 未指定だと API が補完した値との差分が出続けるため明示する
  billing_view_arn = "arn:aws:billing::${local.management_account_id}:billingview/primary"

  # クレジットと返金を除いた実際の利用額で判定する
  filter_expression {
    not {
      dimensions {
        key    = "RECORD_TYPE"
        values = ["Credit", "Refund"]
      }
    }
  }

  dynamic "notification" {
    for_each = local.budget_notifications
    content {
      notification_type          = notification.value.type
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      subscriber_email_addresses = ["aws-administrator@mycroblog.dev"]
    }
  }
}

# 初期設定でコンソールから作成した予算 (100USD Badget) を取り込み、名前を変えて作り直す
import {
  to = aws_budgets_budget.monthly
  id = "${local.management_account_id}:100USD Badget"
}
