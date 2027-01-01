"""SNS に届いた CloudWatch アラームの通知から Better Stack の Incident を作り、OK に戻ったら解決済みにする (betterstack.tf)。

API: https://betterstack.com/docs/uptime/api/create-a-new-incident/
"""

import json
import os
import urllib.parse
import urllib.request

import boto3

API = "https://incidents.betterstack.com/api/v8/incidents"
USER_AGENT = "mycroblog-infra-betterstack-incidents (https://github.com/mycroblog/infra, 1)"


def handler(event, context):
    # 失敗したら例外で終わる。SNS からの非同期呼び出しは Lambda が再試行する
    token = boto3.client("secretsmanager").get_secret_value(SecretId=os.environ["SECRET_ID"])
    token = token["SecretString"].strip()
    for record in event["Records"]:
        sync(token, json.loads(record["Sns"]["Message"]))


def sync(token, alarm):
    # 復旧の通知から同じ Incident を探すための印。Incident のメタデータ Alert に入れる
    key = alarm["AlarmArn"]
    query = urllib.parse.urlencode({"resolved": "false", "metadata[Alert]": key})
    # 再試行のたびに探し直すので、作成の応答だけが失われても二重に作らない
    found = request(token, "GET", f"{API}?{query}")["data"]

    state = alarm["NewStateValue"]
    if state == "ALARM" and not found:
        request(token, "POST", API, incident(alarm, key))
    elif state == "OK":
        for item in found:
            request(token, "POST", f"{API}/{item['id']}/resolve", {"resolved_by": "CloudWatch"})


def incident(alarm, key):
    region = key.split(":")[3]
    name = alarm["AlarmName"]
    url = (
        f"https://{region}.console.aws.amazon.com/cloudwatch/home?region={region}"
        f"#alarmsV2:alarm/{urllib.parse.quote(name, safe='')}"
    )
    # AlarmDescription は "Severity: <severity>. Runbook: <url>" (mycroblog/my の monitoring-aws)
    details = [alarm.get("NewStateReason"), alarm.get("AlarmDescription"), url]
    return {
        "requester_email": os.environ["REQUESTER_EMAIL"],
        "name": os.environ["HOST"],
        "summary": name,
        "description": "\n\n".join(s for s in details if s),
        "email": True,
        "call": False,
        "sms": False,
        "push": False,
        "metadata": {"Alert": key},
    }


def request(token, method, url, body=None):
    req = urllib.request.Request(
        url,
        method=method,
        data=None if body is None else json.dumps(body).encode(),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
            "User-Agent": USER_AGENT,
        },
    )
    with urllib.request.urlopen(req, timeout=10) as response:
        return json.load(response)
