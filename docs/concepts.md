# Disaster Recovery Concepts

## High Availability vs Disaster Recovery

| | High Availability (HA) | Disaster Recovery (DR) |
|---|---|---|
| Handles | Small component failures | Loss of the whole primary environment |
| Example | One of two EC2 instances behind a load balancer crashes | The entire `ap-south-1` region goes down |
| Mechanism | Redundancy in the same region (multi-instance / multi-AZ) | Backups + standby environment in another region |

## Core terms

**RPO – Recovery Point Objective**: how much *data loss* the business can tolerate, measured in time.
Backup at 10:00, disaster at 10:20 → 20 minutes of data lost. With an RPO of 30 min this is acceptable;
with an RPO of 5 min it is not (you would need backups at least every 5 minutes).

**RTO – Recovery Time Objective**: how long the application may stay *unavailable*.
Disaster at 10:20, service restored 10:50 → 30 min downtime. With an RTO of 60 min this meets the target.

**Failover**: switching from the primary region to the DR region.

**Failback**: switching back from the DR region to the primary once it is healthy again.

## Why the data lives on a separate EBS volume

The root volume is deleted with the instance. Keeping application data on its own volume means
that when the EC2 instance dies, the data volume survives and can simply be re-attached to a
replacement instance built from the AMI.

## Recovery assets used in this project

| Asset | Protects | Restores |
|---|---|---|
| **AMI** of the EC2 instance | OS, Nginx, app code, config | A new identical server |
| **EBS snapshot** of the data volume | Application data (`orders.txt`) | A new data volume at the snapshot's point in time |
| **Cross-region copy** of both | Region-wide outage | The whole stack in another region |
