
#!/bin/bash

# ==========================================
# AWS EC2 AUTOMATED AMI + EBS BACKUP
# ==========================================

set -Eeuo pipefail

# Configuration
INSTANCE_ID="${1:?Usage: $0 <instance-id>}"
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
BACKUP_DIR="/var/log/ec2-backups"
LOG_FILE="$BACKUP_DIR/backup.log"
LOCK_FILE="/var/lock/ec2-backup-${INSTANCE_ID}.lock"

mkdir -p "$BACKUP_DIR"

# Prevent overlapping backups
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    echo "Another backup is already running."
    exit 1
fi

log() {
    echo "[$(date -u '+%Y-%m-%d %H:%M:%S UTC')] $*" | tee -a "$LOG_FILE"
}

fail() {
    log "ERROR: $*"
    exit 1
}

# Check AWS CLI
command -v aws >/dev/null 2>&1 || fail "AWS CLI not installed."

# Check AWS credentials and permissions
aws sts get-caller-identity --region "$REGION" >/dev/null \
    || fail "AWS authentication failed."

log "Starting EC2 backup for $INSTANCE_ID"

# Get instance state
STATE=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --region "$REGION" \
    --query 'Reservations[0].Instances[0].State.Name' \
    --output text)

[[ "$STATE" != "None" ]] || fail "Instance not found."

if [[ "$STATE" != "running" && "$STATE" != "stopped" ]]; then
    fail "Instance state is $STATE. Backup not started."
fi

# Get instance name
INSTANCE_NAME=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --region "$REGION" \
    --query "Reservations[0].Instances[0].Tags[?Key=='Name'] | [0].Value" \
    --output text)

if [[ -z "$INSTANCE_NAME" || "$INSTANCE_NAME" == "None" ]]; then
    INSTANCE_NAME="$INSTANCE_ID"
fi

# Generate backup name
TIMESTAMP=$(date -u '+%Y%m%d-%H%M%S')
AMI_NAME="${INSTANCE_NAME}-backup-${TIMESTAMP}"

# Sanitize AMI name
AMI_NAME=$(echo "$AMI_NAME" | tr ' ' '-' | tr -cd '[:alnum:]._-')

log "Instance: $INSTANCE_NAME"
log "Creating AMI: $AMI_NAME"

# Create AMI and automatically snapshot attached EBS volumes
AMI_ID=$(aws ec2 create-image \
    --instance-id "$INSTANCE_ID" \
    --name "$AMI_NAME" \
    --description "Automated backup of $INSTANCE_ID at $TIMESTAMP" \
    --no-reboot \
    --tag-specifications \
    "ResourceType=image,Tags=[{Key=Name,Value=$AMI_NAME},{Key=BackupType,Value=Automated},{Key=SourceInstance,Value=$INSTANCE_ID}]" \
    "ResourceType=snapshot,Tags=[{Key=Name,Value=$AMI_NAME},{Key=BackupType,Value=Automated},{Key=SourceInstance,Value=$INSTANCE_ID}]" \
    --region "$REGION" \
    --query 'ImageId' \
    --output text) || fail "AMI creation failed."

log "AMI creation initiated: $AMI_ID"

# Wait for AMI to become available
log "Waiting for AMI availability..."

aws ec2 wait image-available \
    --image-ids "$AMI_ID" \
    --region "$REGION" \
    || fail "AMI did not become available."

log "AMI successfully created: $AMI_ID"

# Display associated EBS snapshots
SNAPSHOTS=$(aws ec2 describe-images \
    --image-ids "$AMI_ID" \
    --region "$REGION" \
    --query 'Images[0].BlockDeviceMappings[*].Ebs.SnapshotId' \
    --output text)

log "Associated EBS snapshots: $SNAPSHOTS"

log "=========================================="
log "BACKUP COMPLETED SUCCESSFULLY"
log "Instance: $INSTANCE_ID"
log "AMI ID: $AMI_ID"
log "Snapshots: $SNAPSHOTS"
log "=========================================="
