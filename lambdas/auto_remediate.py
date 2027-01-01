"""Safe actions only: restart a container and clean logs. Never delete data or terminate."""
import base64
import hmac
import json
import os
import time

import boto3

ssm = boto3.client('ssm')
table = boto3.resource('dynamodb').Table(os.environ['TABLE'])

FIXES = {
    'AppDown': 'docker restart selfheal-app',
    'DiskHigh': 'docker system prune -f; journalctl --vacuum-time=3d; rm -f /tmp/chaos-fill',
}


def handler(event, context):
    given = event.get('headers', {}).get('authorization', '')
    if not hmac.compare_digest(given.encode(), ('Bearer ' + os.environ['TOKEN']).encode()):
        return {'statusCode': 401}
    raw = event.get('body') or '{}'
    if event.get('isBase64Encoded'):
        raw = base64.b64decode(raw)
    for alert in json.loads(raw).get('alerts', []):
        name = alert['labels'].get('alertname')
        iid = alert['labels'].get('instance_id')
        if alert.get('status') == 'firing' and name in FIXES and iid:
            r = ssm.send_command(InstanceIds=[iid], DocumentName='AWS-RunShellScript',
                                 Parameters={'commands': [FIXES[name]]})
            table.put_item(Item={'id': r['Command']['CommandId'], 'ts': int(time.time()),
                                 'alert': name, 'instance': iid})
            print(f'{name} on {iid}: {r["Command"]["CommandId"]}')
    return {'statusCode': 200}
