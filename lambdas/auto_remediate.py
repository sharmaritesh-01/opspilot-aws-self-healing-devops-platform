import os, time, boto3

ssm = boto3.client('ssm')
table = boto3.resource('dynamodb').Table(os.environ['TABLE'])

def handler(event, context):
    instance = os.environ['INSTANCE_ID']
    r = ssm.send_command(
        InstanceIds=[instance],
        DocumentName='AWS-RunShellScript',
        Parameters={'commands': ['docker restart app']})
    table.put_item(Item={'id': r['Command']['CommandId'],
                         'ts': int(time.time()), 'instance': instance})
