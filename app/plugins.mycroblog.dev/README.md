# plugins.mycroblog.dev

mycroblog/plugin が配るプラグインの apt リポジトリです。中身は mycroblog/plugin の GitHub Actions がタグ `plugins/*/v*` から R2 にアップロードし、ここではその置き場所、署名鍵、認証情報を管理します。

| リソース | 中身 |
|---|---|
| R2 バケット `mycroblog-plugins` | `https://plugins.mycroblog.dev/` で公開する。`apt/dists/`、`apt/pool/`、`apt/mycroblog.asc` |
| R2 バケット `mycroblog-plugins-state` | 非公開。reprepro の `db/` と `conf/` |
| R2 API トークン | 2 つのバケットのオブジェクトの読み書きだけができる |
| 署名鍵 | ed25519、期限なし、世代ごとに作る (`signing.tf`) |
| mycroblog/plugin の Environment `apt` | タグ `plugins/*/v*` だけが使える |

Environment `apt` には次の値を登録します。

| 種類 | 名前 | 値 |
|---|---|---|
| Variable | `R2_ACCOUNT_ID` | Cloudflare のアカウント ID |
| Variable | `R2_PUBLIC_BUCKET` | `mycroblog-plugins` |
| Variable | `R2_STATE_BUCKET` | `mycroblog-plugins-state` |
| Variable | `APT_PUBLIC_KEYS` | 全世代の公開鍵 (ASCII armor の連結) |
| Secret | `R2_ACCESS_KEY_ID` | トークンの ID |
| Secret | `R2_SECRET_ACCESS_KEY` | トークンの値の SHA-256 |
| Secret | `APT_SIGNING_KEY` | いま署名に使う世代の秘密鍵 (ASCII armor) |
| Secret | `APT_SIGNING_KEY_PASSPHRASE` | その秘密鍵のパスフレーズ |

## 必要な権限

- CI の Cloudflare トークン: apply 用に R2 の編集と Account API Tokens の編集、plan 用にそれぞれの読み取り
- GitHub App: apply 用に Environments・Secrets・Variables の書き込み

## 署名鍵のローテーション

apt の利用者は、手元にある公開鍵 (`signed-by`) で署名を検証します。新しい鍵で署名する前に、新しい公開鍵を利用者に届けておく必要があります。

1. `signing.tf` の `apt_signing_keys` に新しい世代を足して apply します。`APT_PUBLIC_KEYS` に新しい公開鍵が加わり、mycroblog/plugin が新旧両方の鍵を配り始めます。署名はまだ古い鍵のままです。
2. 利用者に新しい鍵が行き渡ったら、`apt_signing_key` を新しい世代に切り替えて apply します。`APT_SIGNING_KEY` が新しい鍵になります。
3. 古い鍵を配るのをやめる時は、`apt_signing_keys` から古い世代を外し、`removed` ブロックで state から外します (`prevent_destroy` が付いているため)。

## トークンの作り直し

トークンを作り直すと、新しいキーが Environment `apt` の Secret に書き込まれます。

```sh
tofu apply -replace=cloudflare_account_token.apt
```
