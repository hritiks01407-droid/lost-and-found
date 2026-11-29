#!/bin/bash
set -euxo pipefail

# ---------------------------------------------------------
# 1. Mount the dedicated Amazon EBS data volume (/mnt/app-data)
#    Handles both Xen (/dev/xvdf) and Nitro (/dev/nvme1n1) device names
# ---------------------------------------------------------
DATA_DEV=""
if [ -b /dev/xvdf ]; then
  DATA_DEV="/dev/xvdf"
elif [ -b /dev/nvme1n1 ]; then
  DATA_DEV="/dev/nvme1n1"
fi

mkdir -p /mnt/app-data
if [ -n "$DATA_DEV" ]; then
  if ! blkid "$DATA_DEV"; then
    mkfs -t xfs "$DATA_DEV"
  fi
  mount "$DATA_DEV" /mnt/app-data
  UUID=$(blkid -s UUID -o value "$DATA_DEV")
  if ! grep -q "$UUID" /etc/fstab; then
    echo "UUID=$UUID  /mnt/app-data  xfs  defaults,nofail  0  2" >> /etc/fstab
  fi
fi

# ---------------------------------------------------------
# 2. Install Nginx, Git, and AWS CLI
# ---------------------------------------------------------
dnf update -y
dnf install -y nginx git awscli

# ---------------------------------------------------------
# 3. Clone GitHub repo into Nginx web root
# ---------------------------------------------------------
rm -rf /usr/share/nginx/html/*
git clone "${github_repo_url}" /usr/share/nginx/html

# ---------------------------------------------------------
# 4. Configure /health endpoint for ALB Target Group
# ---------------------------------------------------------
cat << 'EOF' > /etc/nginx/default.d/health.conf
location /health {
    access_log off;
    return 200 "OK\n";
    add_header Content-Type text/plain;
}
EOF

systemctl enable nginx
systemctl restart nginx

# ---------------------------------------------------------
# 5. Verify IAM Role + S3 integration (sync build & boot log)
# ---------------------------------------------------------
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" || true)
INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id || hostname)

echo "Deployed from ${github_repo_url} on $INSTANCE_ID at $(date -u)" >> /mnt/app-data/deploy.log
aws s3 sync /usr/share/nginx/html "s3://${s3_bucket_name}/site-backup/" --exclude ".git/*" || true
aws s3 cp /mnt/app-data/deploy.log "s3://${s3_bucket_name}/logs/$INSTANCE_ID-deploy.log" || true
