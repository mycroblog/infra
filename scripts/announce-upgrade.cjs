// サーバーのバージョンアップのお知らせを公開し、以前のバージョンのお知らせを取り下げる。
// .github/workflows/announce-upgrade.yml の mycroblog/script-action から、API のクライアント my を渡して実行する。

const { readFileSync } = require("node:fs");
const { setTimeout: sleep } = require("node:timers/promises");

const title = (version) => `mycroblog v${version} has arrived`;
// 取り下げる対象はこの形のタイトルだけ。title を変えるときは、公開中のお知らせのタイトルにも一致するようにすること
const titlePattern = /^mycroblog v(\d+\.\d+\.\d+) has arrived$/;
const text = (version) => `This server now runs mycroblog v${version}.

See the [release notes on GitHub](https://github.com/mycroblog/my/releases/tag/v${version}) for what changed.`;

const waitSeconds = 600;
const pollSeconds = 10;
// 切り替え中は新旧のサーバーが交互に応答しうるため、続けてこの回数だけ新しいバージョンが返るのを待つ
const stableCount = 3;

/** locals の version。required_providers の version と区別するため、直後に image_digest があるものを探す。 */
function declaredVersion(path) {
  const found = [...readFileSync(path, "utf8").matchAll(/^\s*version\s*=\s*"(\d+\.\d+\.\d+)"\s*\n\s*image_digest\s*=/gm)];
  if (found.length !== 1) throw new Error(`${path} の locals.version を特定できません`);
  return found[0][1];
}

function isAtLeast(version, expected) {
  const [a, b] = [version, expected].map((v) => v.split(".").map(Number));
  const i = a.findIndex((n, at) => n !== b[at]);
  return i === -1 || a[i] > b[i];
}

/** サーバーが expected 以降のバージョンで応答するのを待ち、そのバージョンを返す。 */
async function waitFor(my, expected) {
  const deadline = Date.now() + waitSeconds * 1000;
  let last;
  for (let count = 1; ; ) {
    let version;
    try {
      version = (await my.GET("/instance")).data.version.replace(/^v/, "");
    } catch (error) {
      version = `(${error.message})`;
    }
    count = version === last ? count + 1 : 1;
    last = version;
    if (/^\d+\.\d+\.\d+$/.test(version) && isAtLeast(version, expected) && count >= stableCount) return version;
    if (Date.now() >= deadline) throw new Error(`サーバーが v${expected} になりません (最後の応答: ${version})`);
    await sleep(pollSeconds * 1000);
  }
}

module.exports = async function announceUpgrade({ my, mykit, versionFile }) {
  const version = await waitFor(my, declaredVersion(versionFile));

  const ours = [];
  const announcements = mykit.all(
    async (cursor) => (await my.GET("/admin/announcements", { params: { query: { limit: 40, cursor } } })).data,
  );
  for await (const { id, state, title } of announcements) {
    const of = titlePattern.exec(title)?.[1];
    if (of !== undefined) ours.push({ id, state, version: of });
  }

  // 手で取り下げたものを公開し直さないよう、状態によらず同じバージョンのお知らせがあれば公開しない
  if (ours.some((a) => a.version === version)) console.log(`v${version} のお知らせは公開済みです`);
  else {
    await my.POST("/admin/announcements", { body: { title: title(version), text: text(version), publish: true } });
    console.log(`v${version} のお知らせを公開しました`);
  }
  for (const a of ours) {
    if (a.version === version || a.state !== "published") continue;
    await my.POST("/admin/announcements/{id}/withdraw", { params: { path: { id: a.id } } });
    console.log(`v${a.version} のお知らせを取り下げました`);
  }
};
