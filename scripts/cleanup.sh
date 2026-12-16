#!/usr/bin/env bash
# Sab kuch delete karta hai taake bill na aaye
set -uo pipefail
export AWS_PAGER="" AWS_REGION=ap-south-1
APP=ecs-cicd-demo

aws ecs delete-service --cluster $APP --service $APP --force >/dev/null
echo "Tasks band hone ka intezar..."
aws ecs wait services-inactive --cluster $APP --services $APP
aws ecs delete-cluster --cluster $APP >/dev/null
aws ecr delete-repository --repository-name $APP --force >/dev/null
aws logs delete-log-group --log-group-name /ecs/$APP

aws iam delete-role-policy --role-name $APP-github --policy-name deploy
aws iam delete-role --role-name $APP-github
aws iam detach-role-policy --role-name $APP-execution \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy
aws iam delete-role --role-name $APP-execution

SG=$(aws ec2 describe-security-groups --filters Name=group-name,Values=$APP \
  --query 'SecurityGroups[0].GroupId' --output text)
for i in 1 2 3 4 5 6; do
  aws ec2 delete-security-group --group-id "$SG" >/dev/null 2>&1 && break
  sleep 20
done
echo "Cleanup mukammal. AWS console mein ek dafa check kar lein."
