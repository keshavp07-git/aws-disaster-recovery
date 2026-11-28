#!/usr/bin/env bash
# Appends sample orders to /production-data/orders.txt
# Usage: sudo ./03-populate-data.sh 1   -> orders 101-103 (before snapshot)
#        sudo ./03-populate-data.sh 2   -> orders 104-106 (after snapshot)
set -euo pipefail
FILE="/production-data/orders.txt"

case "${1:-1}" in
  1) cat >> "$FILE" <<'DATA'
101,Aditya,2500
102,Rahul,1800
103,Priya,3200
DATA
  ;;
  2) cat >> "$FILE" <<'DATA'
104,Neha,1500
105,Karan,2750
106,Sneha,990
DATA
  ;;
  *) echo "Usage: $0 [1|2]"; exit 1 ;;
esac
echo "Orders now in $FILE:"; cat "$FILE"
