# ECS + ECR CI/CD (simple project)

    git push -> GitHub Actions -> test -> Docker build -> ECR push -> ECS Fargate deploy

## Zaroorat
- AWS account (admin access wala user) aur GitHub account

## Steps
1. GitHub par nayi repo banayen (maslan `ecs-cicd-demo`). Abhi code push na karein.
2. AWS console mein region **Mumbai (ap-south-1)** select karke **CloudShell** kholen.
3. CloudShell mein `ecs-cicd-demo.zip` upload karein (Actions > Upload file), phir:

       unzip ecs-cicd-demo.zip && cd ecs-cicd-demo
       bash scripts/setup-aws.sh YOUR_GITHUB_USERNAME/ecs-cicd-demo

4. GitHub repo > Settings > Secrets and variables > Actions > **Variables** tab >
   New repository variable: `AWS_ACCOUNT_ID` (value script aakhir mein dikhata hai).
5. Apne computer par zip extract karke, us folder mein:

       git init -b main
       git add .
       git commit -m "first deploy"
       git remote add origin https://github.com/YOUR_GITHUB_USERNAME/ecs-cicd-demo.git
       git push -u origin main

6. GitHub ke **Actions** tab mein pipeline dekhen.
7. Green hone ke baad CloudShell mein: `bash scripts/get-url.sh`

## Test karein ke CI/CD chal raha hai
`app.js` mein "Hello from ECS!" badlen, commit aur push karein. Pipeline ke baad
`get-url.sh` dobara chalayen (har deploy par IP badalta hai).

## Aam masle
| Error | Hal |
| --- | --- |
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | Script mein username/repo bilkul sahi (capital/small bhi) likhen aur dobara chalayen; branch `main` honi chahiye |
| Role ARN mein account ID khali | `AWS_ACCOUNT_ID` Variables tab mein banayen, Secrets mein nahi |
| Deploy step fail / rollback | ECS > cluster > service > Events, aur CloudWatch logs `/ecs/ecs-cicd-demo` |

## Kharcha
Task chalta rahe to Fargate aur public IP ka bill aata hai. Kaam khatam ho to:

    bash scripts/cleanup.sh
