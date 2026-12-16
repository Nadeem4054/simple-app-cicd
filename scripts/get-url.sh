#!/usr/bin/env bash
# Running app ka URL
set -euo pipefail
export AWS_PAGER="" AWS_REGION=ap-south-1
APP=ecs-cicd-demo
TASK=$(aws ecs list-tasks --cluster $APP --service-name $APP --query 'taskArns[0]' --output text)
[ "$TASK" != "None" ] || { echo "Abhi koi task nahi chal raha"; exit 1; }
ENI=$(aws ecs describe-tasks --cluster $APP --tasks "$TASK" \
  --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value" --output text)
IP=$(aws ec2 describe-network-interfaces --network-interface-ids "$ENI" \
  --query 'NetworkInterfaces[0].Association.PublicIp' --output text)
echo "http://$IP:3000"
