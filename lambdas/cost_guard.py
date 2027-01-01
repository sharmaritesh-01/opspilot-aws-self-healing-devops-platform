"""Stops and starts the dev stack. Input: {"action": "stop"} or {"action": "start"}."""
import json
import os

import boto3

asg = boto3.client('autoscaling')
rds = boto3.client('rds')
ssm = boto3.client('ssm')

ASG, DB, PARAM = os.environ['ASG_NAME'], os.environ['DB_ID'], os.environ['PARAM']


def handler(event, context):
    action = event.get('action')
    group = asg.describe_auto_scaling_groups(AutoScalingGroupNames=[ASG])['AutoScalingGroups'][0]
    db = rds.describe_db_instances(DBInstanceIdentifier=DB)['DBInstances'][0]
    status = db['DBInstanceStatus']

    if action == 'stop':
        if group['DesiredCapacity'] > 0:  # do not overwrite the saved size with zeros
            size = {'min': group['MinSize'], 'desired': group['DesiredCapacity']}
            ssm.put_parameter(Name=PARAM, Value=json.dumps(size), Type='String', Overwrite=True)
        asg.update_auto_scaling_group(AutoScalingGroupName=ASG, MinSize=0, DesiredCapacity=0)
        if status == 'available' and not db.get('ReadReplicaDBInstanceIdentifiers'):
            rds.stop_db_instance(DBInstanceIdentifier=DB)
    elif action == 'start':
        if status == 'stopped':
            rds.start_db_instance(DBInstanceIdentifier=DB)
        try:
            size = json.loads(ssm.get_parameter(Name=PARAM)['Parameter']['Value'])
        except ssm.exceptions.ParameterNotFound:
            size = {'min': 2, 'desired': 2}
        asg.update_auto_scaling_group(AutoScalingGroupName=ASG, MinSize=size['min'],
                                      DesiredCapacity=size['desired'])
    else:
        raise ValueError('action must be stop or start')
    return {'done': action, 'db_status_before': status}
