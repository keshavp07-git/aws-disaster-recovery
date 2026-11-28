# AWS CLI Equivalents

The tutorial performs everything in the console. These are the same steps via the AWS CLI,
which is how you would automate it in a real environment. Replace the `<placeholders>`.

```bash
# Enable the Hyderabad region (once)
aws account enable-region --region-name ap-south-2

# Recovery points (primary region)
aws ec2 create-image    --region ap-south-1 --instance-id <i-xxxx> --name dr-prod-ami --no-reboot
aws ec2 create-snapshot --region ap-south-1 --volume-id <vol-xxxx> --description "dr-prod-data"

# Scenario 1 - rebuild the server from the AMI (same AZ as the data volume!)
aws ec2 run-instances --region ap-south-1 --image-id <ami-xxxx> --instance-type t3.micro \
  --key-name <key> --security-group-ids <sg-xxxx> \
  --placement AvailabilityZone=ap-south-1b
aws ec2 attach-volume --region ap-south-1 --volume-id <vol-xxxx> --instance-id <i-new> --device /dev/sdf

# Scenario 2 - restore the data volume from a snapshot
aws ec2 create-volume --region ap-south-1 --snapshot-id <snap-xxxx> \
  --availability-zone ap-south-1b --volume-type gp3
aws ec2 attach-volume --region ap-south-1 --volume-id <vol-restored> --instance-id <i-xxxx> --device /dev/sdf

# Scenario 3 - copy recovery points to the DR region (do this continuously, not after the disaster)
aws ec2 copy-image    --source-region ap-south-1 --source-image-id <ami-xxxx> \
  --region ap-south-2 --name dr-prod-ami-hyd
aws ec2 copy-snapshot --source-region ap-south-1 --source-snapshot-id <snap-xxxx> \
  --region ap-south-2 --description "dr-prod-data-hyd"

# In the DR region: launch from the copied AMI, then restore data from the copied snapshot
aws ec2 run-instances --region ap-south-2 --image-id <ami-hyd> --instance-type t3.micro \
  --key-name <hyd-key> --security-group-ids <sg-hyd> --placement AvailabilityZone=ap-south-2c
aws ec2 create-volume --region ap-south-2 --snapshot-id <snap-hyd> \
  --availability-zone ap-south-2c --volume-type gp3
aws ec2 attach-volume --region ap-south-2 --volume-id <vol-hyd> --instance-id <i-hyd> --device /dev/sdf
```

After attaching, SSH in and run `sudo scripts/02-mount-data-volume.sh <device>` (no `--format`).
