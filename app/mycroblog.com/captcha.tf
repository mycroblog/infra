# サインイン、サインアップ、パスワードリセットの申請のフォームを Cloudflare Turnstile で守る (mycroblog.tf の settings の captcha)。
# mycroblog/my の docs/operations/captcha.md を参照。3 つのページを開いたブラウザは Cloudflare に直接つながり、
# IP アドレスやブラウザの情報が Cloudflare に渡るため、インスタンスのプライバシーポリシーに書くこと。
#
# ウィジェットはサイトキーとシークレットキーを持ち、シークレットキーはモジュールが作る secret (my-captcha-secret-key) に書き込む。
# 値は state に入る (state は Cloud KMS で暗号化している)。
#
# タスクは version のない secret では起動しないため、初回は secret を先に作って値を書き込んでから、残りを apply する:
#   tofu apply -target=module.mycroblog.module.secrets -target=cloudflare_turnstile_widget.this
#   tofu apply -target=aws_secretsmanager_secret_version.captcha_secret_key

resource "cloudflare_turnstile_widget" "this" {
  account_id = local.cloudflare_account_id
  name       = local.domain
  # サーバーは siteverify の応答のホスト名が host と一致しないトークンを拒否する
  domains = [local.domain]
  # 普段は何もさせず、必要なときだけチェックボックスを出す (docs の推奨)
  mode = "managed"
}

# write-only のため、シークレットキーを作り直したら secret_string_wo_version を上げる。サーバーは起動時にしか読まないため、タスクを入れ替える
resource "aws_secretsmanager_secret_version" "captcha_secret_key" {
  secret_id                = "my-captcha-secret-key"
  secret_string_wo         = cloudflare_turnstile_widget.this.secret
  secret_string_wo_version = 1
}
