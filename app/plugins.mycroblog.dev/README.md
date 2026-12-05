# plugins.mycroblog.dev

mycroblog/plugin が配るプラグインの apt リポジトリです。中身は mycroblog/plugin の GitHub Actions がタグ `plugins/*/v*` から R2 にアップロードし、ここではその置き場所と認証情報を管理します。

| リソース | 中身 |
|---|---|
| R2 バケット `mycroblog-plugins` | `https://plugins.mycroblog.dev/` で公開する。`apt/dists/`、`apt/pool/`、`apt/mycroblog.asc` |
| R2 バケット `mycroblog-plugins-state` | 非公開。reprepro の `db/` と `conf/` |
| R2 API トークン | 2 つのバケットのオブジェクトの読み書きだけができる |
| mycroblog/plugin の Environment `apt` | タグ `plugins/*/v*` だけが使える。Variable `R2_ACCOUNT_ID`、`R2_PUBLIC_BUCKET`、`R2_STATE_BUCKET` と Secret `R2_ACCESS_KEY_ID`、`R2_SECRET_ACCESS_KEY` を OpenTofu が登録する |

## 必要な権限

- CI の Cloudflare トークン: apply 用に R2 の編集と Account API Tokens の編集、plan 用にそれぞれの読み取り
- GitHub App: apply 用に Environments・Secrets・Variables の書き込み (付与済み)

## apt の署名鍵

署名用の秘密鍵は state に入れないため、OpenTofu では作らず、手元で作って Secret `APT_SIGNING_KEY` に登録します。
ed25519 は trixie の apt (sqv) が受け付け、noble と resolute でも検証できます。期限は付けず、失効証明書を手元に保管します。

```sh
export GNUPGHOME=$(mktemp -d)
gpg --batch --passphrase '' --quick-generate-key 'mycroblog plugins <noreply@mycroblog.dev>' ed25519 sign never
fpr=$(gpg --list-keys --with-colons | awk -F: '/^fpr/ { print $10; exit }')

# 秘密鍵を登録する (値は標準入力から渡し、コマンドラインやファイルに残さない)
gpg --export-secret-keys --armor "$fpr" | gh secret set APT_SIGNING_KEY --repo mycroblog/plugin --env apt

# 公開鍵 (apt/mycroblog.asc として配布する) を mycroblog/plugin に渡す
gpg --export --armor "$fpr" > mycroblog.asc

# 失効証明書を安全な場所に保管してから、一時的な鍵束を消す
cp "$GNUPGHOME/openpgp-revocs.d/$fpr.rev" <保管先>
rm -rf "$GNUPGHOME"
```

鍵にパスフレーズを付ける場合は、`--passphrase` に指定し、同じ値を Secret `APT_SIGNING_KEY_PASSPHRASE` に登録します。

## トークンの作り直し

トークンを作り直すと、新しいキーが Environment `apt` の Secret に書き込まれます。

```sh
tofu apply -replace=cloudflare_account_token.apt
```
