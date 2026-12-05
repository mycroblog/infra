# plugins.mycroblog.dev

mycroblog/plugin が配るプラグインの apt リポジトリです。中身は mycroblog/plugin の GitHub Actions がタグ `plugins/*/v*` から R2 にアップロードし、ここではその置き場所、署名鍵、認証情報を管理します。

| リソース | 中身 |
|---|---|
| R2 バケット `mycroblog-plugins` | `https://plugins.mycroblog.dev/` で公開する。`/` は `/index.html` に書き換える |
| R2 API トークン | `mycroblog-plugins` のオブジェクトの読み書きだけができる |
| 署名鍵 | ed25519、期限なし、世代ごとに作る (`signing.tf`) |
| mycroblog/plugin の Environment `apt` | タグ `plugins/*/v*` だけが使える |

Environment `apt` には次の値を登録します。

| 種類 | 名前 | 値 |
|---|---|---|
| Variable | `R2_ACCOUNT_ID` | Cloudflare のアカウント ID |
| Variable | `R2_PUBLIC_BUCKET` | `mycroblog-plugins` |
| Secret | `R2_ACCESS_KEY_ID` | トークンの ID |
| Secret | `R2_SECRET_ACCESS_KEY` | トークンの値の SHA-256 |
| Secret | `APT_SIGNING_KEY` | いま署名に使う世代の秘密鍵 (ASCII armor) |
| Secret | `APT_SIGNING_KEY_PASSPHRASE` | その秘密鍵のパスフレーズ |

## 必要な権限

- CI の Cloudflare トークン: apply 用に R2 の編集と Account API Tokens の編集、plan 用にそれぞれの読み取り
- GitHub App: apply 用に Environments・Secrets・Variables の書き込み

## 署名鍵のローテーション

apt の利用者は、手元にある公開鍵 (`signed-by`) で署名を検証します。公開鍵は mycroblog/plugin の `mycroblog-archive-keyring` パッケージ (`deb/keyring/mycroblog-archive-keyring.asc`) で配られ、各プラグインがこのパッケージを推奨しています。新しい鍵で署名する前に、新しい公開鍵をこのパッケージで利用者に届けておく必要があります。mycroblog/plugin の `deb/publish.sh` は、keyring にない鍵での署名を拒否するので、順番を誤っても公開が止まるだけで、利用者側は壊れません。

1. **鍵を足す** (このリポジトリ): `signing.tf` の `apt_signing_keys` に新しい世代を足して apply します。署名はまだ古い鍵のままです。
2. **公開鍵を配る** (mycroblog/plugin): `tofu output -json apt_signing_keys` で新しい公開鍵を読み、`deb/keyring/mycroblog-archive-keyring.asc` に足して、`deb/keyring/nfpm.yaml` の version を上げた PR を出します。リリースで新しい keyring が公開されます。
3. **署名を切り替える** (このリポジトリ): 利用者に新しい keyring が行き渡ったら、`apt_signing_key` を新しい世代に切り替えて apply します。`APT_SIGNING_KEY` と `APT_SIGNING_KEY_PASSPHRASE` が新しい鍵になります。
4. **古い鍵を外す**: mycroblog/plugin の keyring から古い鍵を外して version を上げ、このリポジトリでは `apt_signing_keys` から古い世代を外して、`removed` ブロックで state から外します (`prevent_destroy` が付いているため)。

## トークンの作り直し

トークンを作り直すと、新しいキーが Environment `apt` の Secret に書き込まれます。

```sh
tofu apply -replace=cloudflare_account_token.apt
```
