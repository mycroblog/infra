# apt リポジトリの署名鍵。ed25519 (署名) と cv25519 (暗号化) の鍵で、自己署名は SHA-512、期限はない。
# trixie の apt が使う sqv と、noble の gpgv で InRelease と Release.gpg を検証できることを確認している。
# 秘密鍵とパスフレーズは state に入る。
# 失効証明書は保管しない (秘密鍵が state にあるので、必要になったらいつでも作れる)。
#
# 鍵は世代ごとに作る。ローテーションでは apt_signing_keys に新しい世代を足し、apt_signing_key をそれに切り替える
# 公開鍵は mycroblog/plugin の mycroblog-archive-keyring で配る (README.md の「署名鍵のローテーション」を参照)。
locals {
  apt_signing_keys = toset(["2026"])
  # Secret APT_SIGNING_KEY に入れる、いま署名に使う世代
  apt_signing_key = "2026"
}

resource "random_password" "apt_signing" {
  for_each = local.apt_signing_keys

  length  = 48
  special = false
}

# 引数のどれかが変わると鍵が作り直され、配った公開鍵で検証できなくなる。誤って消さないよう prevent_destroy を付けている
resource "gpg_key_pair" "apt_signing" {
  for_each = local.apt_signing_keys

  identities = [{
    name  = "mycroblog plugins ${each.key}"
    email = "noreply@mycroblog.dev"
  }]
  passphrase = random_password.apt_signing[each.key].result

  lifecycle {
    prevent_destroy = true
  }
}

output "apt_signing_keys" {
  description = "署名鍵の世代ごとのフィンガープリントと公開鍵"
  value = {
    for k, key in gpg_key_pair.apt_signing : k => {
      fingerprint = key.fingerprint
      public_key  = key.public_key
    }
  }
}
