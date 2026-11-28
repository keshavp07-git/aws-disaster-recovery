# Cleanup – avoid surprise AWS charges

Do this in **both** regions (`ap-south-1` and `ap-south-2`):

1. Terminate all EC2 instances created for the demo.
2. Delete all EBS volumes (original, restored, and DR copies).
3. Deregister the AMIs (EC2 → AMIs → Actions → Deregister AMI).
4. Delete the snapshots (EC2 → Snapshots). Deregistering an AMI does **not** delete its snapshots.
5. Delete the demo security groups and key pairs.

```bash
aws ec2 terminate-instances   --region <region> --instance-ids <i-xxxx>
aws ec2 delete-volume         --region <region> --volume-id <vol-xxxx>
aws ec2 deregister-image      --region <region> --image-id <ami-xxxx>
aws ec2 delete-snapshot       --region <region> --snapshot-id <snap-xxxx>
aws ec2 delete-security-group --region <region> --group-id <sg-xxxx>
aws ec2 delete-key-pair       --region <region> --key-name <key>
```
