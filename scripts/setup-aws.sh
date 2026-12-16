#!/usr/bin/env bash
# AWS CloudShell mein ek dafa chalayen:  bash scripts/setup-aws.sh github-username/repo-name
set -euo pipefail
export AWS_PAGER=""

REPO="${1:?Usage: bash scripts/setup-aws.sh github-username/repo-name}"
export AWS_REGION=ap-south-1
APP=ecs-cicd-demo
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
EXEC_ARN="arn:aws:iam::$ACCOUNT:role/$APP-execution"
OIDC_ARN="arn:aws:iam::$ACCOUNT:oidc-provider/token.actions.githubusercontent.com"
cd "$(dirname "$0")/.."

echo "1) ECR repository"
aws ecr describe-repositories --repository-names $APP >/dev/null 2>&1 ||
  aws ecr create-repository --repository-name $APP >/dev/null

echo "2) Log group aur ECS cluster"
aws logs create-log-group --log-group-name /ecs/$APP 2>/dev/null || true
aws iam create-service-linked-role --aws-service-name ecs.amazonaws.com >/dev/null 2>&1 || true
sleep 10
aws ecs create-cluster --cluster-name $APP >/dev/null

echo "3) ECS execution role"
aws iam get-role --role-name $APP-execution >/dev/null 2>&1 ||
  aws iam create-role --role-name $APP-execution --assume-role-policy-document '{
    "Version":"2012-10-17",
    "Statement":[{"Effect":"Allow","Principal":{"Service":"ecs-tasks.amazonaws.com"},"Action":"sts:AssumeRole"}]
  }' >/dev/null
aws iam attach-role-policy --role-name $APP-execution \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy

echo "4) GitHub OIDC provider aur deploy role"
aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$OIDC_ARN" >/dev/null 2>&1 ||
  aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com \
    --client-id-list sts.amazonaws.com >/dev/null

# Do formats: purana (owner/repo) aur naya (owner@id/repo@id)
OWNER="${REPO%/*}"
NAME="${REPO#*/}"
TRUST=$(cat <<JSON
{"Version":"2012-10-17","Statement":[{"Effect":"Allow",
"Principal":{"Federated":"$OIDC_ARN"},
"Action":"sts:AssumeRoleWithWebIdentity",
"Condition":{
"StringEquals":{"token.actions.githubusercontent.com:aud":"sts.amazonaws.com"},
"StringLike":{"token.actions.githubusercontent.com:sub":[
"repo:$OWNER/$NAME:ref:refs/heads/main",
"repo:$OWNER@*/$NAME@*:ref:refs/heads/main"]}}}]}
JSON
)
if aws iam get-role --role-name $APP-github >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name $APP-github --policy-document "$TRUST"
else
  aws iam create-role --role-name $APP-github --assume-role-policy-document "$TRUST" >/dev/null
fi

aws iam put-role-policy --role-name $APP-github --policy-name deploy --policy-document "$(cat <<JSON
{"Version":"2012-10-17","Statement":[
{"Effect":"Allow","Action":["ecr:GetAuthorizationToken","ecs:RegisterTaskDefinition"],"Resource":"*"},
{"Effect":"Allow","Action":["ecr:BatchCheckLayerAvailability","ecr:InitiateLayerUpload","ecr:UploadLayerPart","ecr:CompleteLayerUpload","ecr:PutImage","ecr:BatchGetImage"],
 "Resource":"arn:aws:ecr:$AWS_REGION:$ACCOUNT:repository/$APP"},
{"Effect":"Allow","Action":["ecs:DescribeServices","ecs:UpdateService"],
 "Resource":"arn:aws:ecs:$AWS_REGION:$ACCOUNT:service/$APP/$APP"},
{"Effect":"Allow","Action":"iam:PassRole","Resource":"$EXEC_ARN"}]}
JSON
)"

echo "5) Network (default VPC, port 3000)"
VPC=$(aws ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text)
[ "$VPC" != "None" ] || { echo "Default VPC nahi mila. Chalayen: aws ec2 create-default-vpc"; exit 1; }
SUBNETS=$(aws ec2 describe-subnets --filters Name=vpc-id,Values=$VPC Name=default-for-az,Values=true \
  --query 'Subnets[].SubnetId' --output text | tr '\t' ',')
SG=$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC Name=group-name,Values=$APP \
  --query 'SecurityGroups[0].GroupId' --output text)
if [ "$SG" = "None" ]; then
  SG=$(aws ec2 create-security-group --group-name $APP --description "$APP" --vpc-id $VPC \
    --query GroupId --output text)
  aws ec2 authorize-security-group-ingress --group-id $SG --protocol tcp --port 3000 --cidr 0.0.0.0/0 >/dev/null
fi

echo "6) ECS service (0 tasks; pehli pipeline 1 kar degi)"
STATUS=$(aws ecs describe-services --cluster $APP --services $APP --query 'services[0].status' --output text)
if [ "$STATUS" != "ACTIVE" ]; then
  sed "s|EXECUTION_ROLE_ARN|$EXEC_ARN|" task-definition.json > /tmp/taskdef.json
  aws ecs register-task-definition --cli-input-json file:///tmp/taskdef.json >/dev/null
  aws ecs create-service --cluster $APP --service-name $APP --task-definition $APP \
    --desired-count 0 --launch-type FARGATE \
    --deployment-configuration "deploymentCircuitBreaker={enable=true,rollback=true}" \
    --network-configuration "awsvpcConfiguration={subnets=[$SUBNETS],securityGroups=[$SG],assignPublicIp=ENABLED}" >/dev/null
fi

echo
echo "Ho gaya! GitHub repo mein ye variable banayen:"
echo "   AWS_ACCOUNT_ID = $ACCOUNT"
