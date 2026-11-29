# AWS Cloud Capstone Project — Infrastructure & Deployment Guide

This project deploys your full-stack/web application (`https://github.com/AyushmaanChauhan/aws-capstone-projec`) onto AWS using **all 7 requested AWS services**:

1. **Amazon VPC** — Custom VPC (`10.0.0.0/16`), Internet Gateway, 2 Public Subnets + 2 Private Subnets across 2 Availability Zones, Route Tables, and layered Security Groups.
2. **AWS IAM** — Least-privilege IAM Role + Instance Profile attached to EC2 so instances access S3 without hardcoded credentials.
3. **Amazon S3** — Versioned, private S3 bucket for site asset backups and EC2 deployment logs.
4. **Amazon EBS** — Encrypted `gp3` root volume (8 GB) + dedicated encrypted `gp3` data volume (10 GB) mounted at `/mnt/app-data`.
5. **Amazon EC2** — Launch Template running Amazon Linux 2023 (`t3.micro`, Free-Tier eligible) with Nginx cloning and serving your GitHub repository.
6. **Elastic Load Balancer (ELB / ALB)** — Application Load Balancer distributing HTTP traffic across 2 AZs with `/health` checks.
7. **Auto Scaling** — Auto Scaling Group (`min: 2`, `desired: 2`, `max: 4`) with a Target Tracking CPU scaling policy (scales out at >50% CPU).

---

## Architecture Diagram

```mermaid
flowchart TB
    User["Internet Users"] -->|"HTTP :80"| ALB["Application Load Balancer (ELB)"]
    subgraph VPC["Amazon VPC (10.0.0.0/16)"]
        subgraph AZ1["Availability Zone A"]
            Pub1["Public Subnet 1 (10.0.1.0/24)"]
            Priv1["Private Subnet 1 (10.0.11.0/24)"]
        end
        subgraph AZ2["Availability Zone B"]
            Pub2["Public Subnet 2 (10.0.2.0/24)"]
            Priv2["Private Subnet 2 (10.0.12.0/24)"]
        end
        ALB -->|"HTTP :80"| EC2_1["EC2 Web Instance 1 + EBS (/mnt/app-data)"]
        ALB -->|"HTTP :80"| EC2_2["EC2 Web Instance 2 + EBS (/mnt/app-data)"]
    end
    ASG["Auto Scaling Group (Min 2 / Max 4)"] -.->|"Manages & Scales"| EC2_1
    ASG -.->|"Manages & Scales"| EC2_2
    EC2_1 -->|"IAM Role (No Keys)"| S3["Amazon S3 Bucket (Backups & Logs)"]
    EC2_2 -->|"IAM Role (No Keys)"| S3
```

---

## Option A: Automated Deployment with Terraform (Recommended)

### Prerequisites
- [Terraform](https://developer.hashicorp.com/terraform/install) installed (`terraform -version`)
- [AWS CLI](https://aws.amazon.com/cli/) installed and configured (`aws configure`)

### Commands
```powershell
cd "C:\Users\Ayushmaan Chauhan\.gemini\antigravity\scratch\aws-capstone-infra"

# 1. Initialize Terraform providers
terraform init

# 2. Preview the AWS resources to be created
terraform plan

# 3. Deploy all 7 AWS services
terraform apply -auto-approve
```

After `terraform apply` finishes, open the printed **`alb_url`** (e.g., `http://aws-capstone-alb-xxxx.us-east-1.elb.amazonaws.com`) in your browser!

### Cleanup (Avoid Unexpected Charges)
```powershell
terraform destroy -auto-approve
```

---

## Option B: Step-by-Step AWS Management Console Guide

Follow these steps in order if you are building or demonstrating the setup manually in the AWS Console:

### Step 1: Amazon VPC
1. Open **VPC Console** → **Create VPC** → choose **VPC only**.
2. Name: `aws-capstone-vpc`, IPv4 CIDR: `10.0.0.0/16` → **Create VPC**.
3. Go to **Internet Gateways** → **Create internet gateway** (`aws-capstone-igw`) → **Actions → Attach to VPC** (`aws-capstone-vpc`).
4. Go to **Subnets** → Create 4 subnets inside `aws-capstone-vpc`:
   - `aws-capstone-public-1`: AZ `us-east-1a`, CIDR `10.0.1.0/24` *(enable Auto-assign public IPv4)*
   - `aws-capstone-public-2`: AZ `us-east-1b`, CIDR `10.0.2.0/24` *(enable Auto-assign public IPv4)*
   - `aws-capstone-private-1`: AZ `us-east-1a`, CIDR `10.0.11.0/24`
   - `aws-capstone-private-2`: AZ `us-east-1b`, CIDR `10.0.12.0/24`
5. Go to **Route Tables** → **Create route table** (`aws-capstone-public-rt`, VPC `aws-capstone-vpc`):
   - **Routes → Edit routes**: Add `0.0.0.0/0` → Target: **Internet Gateway** (`aws-capstone-igw`).
   - **Subnet associations**: Associate `aws-capstone-public-1` and `aws-capstone-public-2`.
6. Go to **Security Groups** and create two groups in `aws-capstone-vpc`:
   - `aws-capstone-alb-sg`: Inbound `HTTP (80)` from `0.0.0.0/0`.
   - `aws-capstone-ec2-sg`: Inbound `HTTP (80)` from Source `aws-capstone-alb-sg` (only the ALB can reach EC2!).

### Step 2: Amazon S3
1. Open **S3 Console** → **Create bucket**.
2. Enter a globally unique name (e.g., `aws-capstone-assets-<your-initials>`).
3. Keep **Block all public access** enabled, enable **Bucket Versioning**, and click **Create bucket**.

### Step 3: AWS IAM
1. Open **IAM Console** → **Roles** → **Create role**.
2. Trusted entity: **AWS service** → Use case: **EC2** → Next.
3. Attach a policy allowing `s3:GetObject`, `s3:PutObject`, `s3:ListBucket` on your S3 bucket (or `AmazonS3FullAccess` for lab simplicity).
4. Name the role `aws-capstone-ec2-role` → **Create role**.

### Step 4: Amazon EC2 & Amazon EBS (Launch Template)
1. Open **EC2 Console** → **Launch Templates** → **Create launch template**.
2. Name: `aws-capstone-lt`, AMI: **Amazon Linux 2023**, Instance type: **`t3.micro`**.
3. **Network settings**: Select security group `aws-capstone-ec2-sg`.
4. **Storage (Volumes)** — **Amazon EBS**:
   - Volume 1 (Root): `8 GiB`, `gp3`.
   - Click **Add new volume**: `10 GiB`, `gp3`, Device `/dev/xvdf` (dedicated EBS data volume).
5. **Advanced details**:
   - **IAM instance profile**: Select `aws-capstone-ec2-role`.
   - **User data**: Paste the contents of `user_data.sh` (replacing `${github_repo_url}` with `https://github.com/AyushmaanChauhan/aws-capstone-projec.git` and `${s3_bucket_name}` with your bucket name).
6. Click **Create launch template**.

### Step 5: Elastic Load Balancer (ELB)
1. Open **EC2 Console** → **Target Groups** → **Create target group**:
   - Type: **Instances**, Name: `aws-capstone-tg`, Protocol: `HTTP:80`, VPC: `aws-capstone-vpc`.
   - Health check path: `/health` → **Create**.
2. Go to **Load Balancers** → **Create load balancer** → **Application Load Balancer**:
   - Name: `aws-capstone-alb`, Scheme: **Internet-facing**.
   - VPC: `aws-capstone-vpc`, Mappings: `aws-capstone-public-1` & `aws-capstone-public-2`.
   - Security group: `aws-capstone-alb-sg`.
   - Listener `HTTP:80` → Forward to `aws-capstone-tg` → **Create load balancer**.

### Step 6: Auto Scaling
1. Open **EC2 Console** → **Auto Scaling Groups** → **Create Auto Scaling group**:
   - Name: `aws-capstone-asg`, Launch template: `aws-capstone-lt`.
   - Network: `aws-capstone-vpc`, Subnets: `aws-capstone-public-1` & `aws-capstone-public-2`.
   - Load balancing: **Attach to an existing load balancer** → select `aws-capstone-tg`.
   - Health checks: Enable **ELB** health checks, grace period `120` seconds.
   - Group size: Desired `2`, Min `2`, Max `4`.
   - Scaling policy: **Target tracking** → Average CPU utilization = `50`.
2. Click **Create Auto Scaling group**.

### Step 7: Verify Everything Works
1. Wait ~2–3 minutes for both EC2 instances to pass `/health` checks in `aws-capstone-tg`.
2. Copy the **DNS name** of `aws-capstone-alb` and open `http://<alb-dns-name>` in your browser—your site from GitHub will load!
3. Check your **S3 bucket** to see `site-backup/` and `logs/<instance-id>-deploy.log` uploaded automatically via the **IAM Role**.
4. *(Demo tip)* Terminate one EC2 instance in the console and watch **Auto Scaling** automatically launch a replacement instance!

---

## Adding a Backend + Database Later
If you add a Node.js/Python backend and database later:
- Run the backend on EC2 (e.g., port `5000` via `systemd`/PM2) and proxy `/api` in Nginx (`proxy_pass http://127.0.0.1:5000;`).
- Place your database (RDS or DB EC2) inside the **Private Subnets** (`10.0.11.0/24`, `10.0.12.0/24`) with a Security Group allowing DB traffic only from `aws-capstone-ec2-sg`.
