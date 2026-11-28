# AWS Disaster Recovery – EC2 Crash, EBS Data Loss & Cross-Region Failover

Hands-on implementation of three real-world disaster recovery scenarios on AWS using AMIs,
EBS snapshots, and cross-region copies between **Mumbai (`ap-south-1`)** and **Hyderabad (`ap-south-2`)**.

> 🎥 **Based on the tutorial:** [AWS Disaster Recovery – Hands-On (YouTube)](https://youtu.be/V3lRPrSzAsk)
> by DevOps Shack. This repo documents my run-through of the lab, plus reusable scripts and CLI equivalents.

![AWS](https://img.shields.io/badge/AWS-EC2%20%7C%20EBS%20%7C%20AMI-orange)
![Nginx](https://img.shields.io/badge/Nginx-web%20server-009639)
![Region](https://img.shields.io/badge/Regions-ap--south--1%20%E2%86%92%20ap--south--2-blue)

---

## What this project demonstrates

| # | Scenario | Failure simulated | Recovery method |
|---|---|---|---|
| 1 | EC2 server crash | Instance terminated | Launch new instance from **AMI**, re-attach surviving **data volume** |
| 2 | Data corruption / deletion | Data volume deleted | Create new volume from **EBS snapshot**, attach and mount |
| 3 | Region outage | Entire Mumbai region "down" | **Cross-region copy** of AMI + snapshot, rebuild in Hyderabad |

## Architecture

```mermaid
flowchart LR
  subgraph P["Primary - Mumbai (ap-south-1)"]
    EC2["EC2 (Ubuntu + Nginx)"]
    ROOT[("Root EBS 20 GB")]
    DATA[("Data EBS 10 GB<br/>/production-data")]
    EC2 --- ROOT
    EC2 --- DATA
  end
  subgraph D["DR - Hyderabad (ap-south-2)"]
    AMI2["Copied AMI"]
    SNAP2["Copied Snapshot"]
    EC2D["Recovered EC2"]
    DATA2[("Restored Data EBS")]
    AMI2 --> EC2D
    SNAP2 --> DATA2
    DATA2 --- EC2D
  end
  ROOT -. AMI .-> AMI2
  DATA -. snapshot copy .-> SNAP2
```

**Design choice:** application data lives on a *separate* EBS volume. If the server dies, the data volume
survives and can be re-attached to a replacement instance.

## DR concepts covered

- **RPO** (Recovery Point Objective) – how much data loss is acceptable
- **RTO** (Recovery Time Objective) – how much downtime is acceptable
- **Failover / Failback** – move to the DR region and return to primary
- **HA vs DR** – small component failures vs losing the whole environment

Details with worked examples: [`docs/concepts.md`](docs/concepts.md)

## Repository structure

```
aws-disaster-recovery/
├── app/
│   └── index.html               # Demo page that reads orders.txt
├── scripts/
│   ├── 01-setup-server.sh       # Install Nginx, deploy app, create symlink
│   ├── 02-mount-data-volume.sh  # Format (first time) and mount data volume
│   └── 03-populate-data.sh      # Add sample orders (batch 1 / batch 2)
├── docs/
│   ├── concepts.md              # RPO, RTO, failover, failback
│   ├── cli-reference.md         # AWS CLI equivalents of every console step
│   └── cleanup.md               # Delete everything to avoid charges
├── .gitignore
└── README.md
```

## Prerequisites

- AWS account with the Hyderabad region (`ap-south-2`) enabled
  (Account → AWS Regions → Enable). It is opt-in and disabled by default.
- SSH client (MobaXterm, OpenSSH, etc.)
- Basic Linux and EC2 knowledge

## Walkthrough

### Step 0 – Build the primary environment (Mumbai)

1. Create a security group `dr-production-sg` (default VPC) allowing **SSH (22)** and **HTTP (80)**.
2. Launch an Ubuntu `t3.micro` instance with a 20 GB root volume, an **ED25519** key pair, and a
   **specific subnet/AZ** (e.g. `ap-south-1b`) so the data volume can be created in the same AZ.
3. SSH in and set up the server:
   ```bash
   git clone https://github.com/keshavp07-git/aws-disaster-recovery.git
   cd aws-disaster-recovery
   ./scripts/01-setup-server.sh
   ```
4. **Create the AMI** of the instance (Actions → Image and templates → Create image).
5. Create a 10 GB EBS volume in the **same AZ**, attach it as `/dev/sdf`, then:
   ```bash
   lsblk                                              # identify the new device
   sudo ./scripts/02-mount-data-volume.sh /dev/nvme1n1 --format
   sudo ./scripts/03-populate-data.sh 1               # orders 101-103
   ```
6. **Create a snapshot** of the data volume (the recovery point, containing orders 101–103).
7. Add more data *after* the snapshot: `sudo ./scripts/03-populate-data.sh 2` (orders 104–106).

The page now shows 6 orders.

### Scenario 1 – EC2 instance failure

1. Terminate the instance. The root volume is deleted; the data volume remains **available**.
2. Launch a new instance from the AMI (same AZ, same security group).
3. Attach the original data volume and mount it (**no** `--format`, that would wipe it):
   ```bash
   sudo ./scripts/02-mount-data-volume.sh /dev/nvme1n1
   ```
4. Refresh the page → **all 6 orders** are present (the live volume was never lost).

### Scenario 2 – Data volume corruption / deletion

1. Simulate the failure: delete `orders.txt`, then detach and delete the data volume.
2. Create a new volume from the snapshot (same AZ) and attach it.
3. Mount it with `02-mount-data-volume.sh` (no `--format`).
4. Refresh the page → **only 3 orders** (101–103), the state at snapshot time.

This is RPO in action: everything written after the snapshot is lost.

### Scenario 3 – Region failure (cross-region failover)

1. Simulate the outage by terminating the Mumbai instance and removing its volumes.
2. In Mumbai, **copy the AMI and the snapshot** to `ap-south-2`.
   > In production, replication is automated and continuous – you never wait for the disaster to copy backups.
3. In Hyderabad: create a security group and a new key pair, then launch an instance from the copied AMI.
4. Create a volume from the copied snapshot **in the same AZ as the new instance** and attach it.
5. Mount it and refresh → the application is back, in the DR region, with the 3 orders from the snapshot.

## Results

| Scenario | Data after recovery | Why |
|---|---|---|
| 1 – EC2 crash | 6 orders | Original data volume survived and was re-attached |
| 2 – Volume loss | 3 orders | Restored from snapshot taken before orders 104–106 |
| 3 – Region failure | 3 orders | Restored from the copied snapshot |

## Key learnings

- An **AMI** recovers the server; a **snapshot** recovers the data. You need both.
- EBS volumes and instances must be in the **same Availability Zone** to attach.
- **Don't re-format** a volume that already has data (`mkfs` erases it).
- Your **snapshot frequency determines your RPO**; how fast you can rebuild determines your **RTO**.
- Backups must be **copied cross-region ahead of time** for region-level DR.
- In production, automate with AWS Backup, Data Lifecycle Manager, Terraform, or scripts, and
  use Route 53 for DNS failover.

## Possible improvements

- Automate AMI/snapshot creation and cross-region copy (AWS Backup or Data Lifecycle Manager)
- Provision both regions with Terraform
- Add `/etc/fstab` entries so the volume auto-mounts on boot
- Route 53 health checks and failover routing instead of changing the IP manually
- Compare with managed options (RDS cross-region replicas, S3 cross-region replication)

## Cleanup

Delete instances, volumes, AMIs, and **snapshots** in both regions when done.
See [`docs/cleanup.md`](docs/cleanup.md).

## Author

**Keshav Prajapati** – [GitHub](https://github.com/keshavp07-git) ·
[LinkedIn](https://linkedin.com/in/keshav-prajapati-912bab168) ·
[Portfolio](https://keshavops.netlify.app)
