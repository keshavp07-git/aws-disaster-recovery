#!/usr/bin/env bash
# Run on the EC2 instance (Ubuntu). Installs Nginx, deploys the demo page,
# and links /production-data/orders.txt into the web root.
set -euo pipefail

sudo apt-get update -y
sudo apt-get install -y nginx
sudo systemctl enable --now nginx

# Replace the default page with our app
sudo rm -f /var/www/html/index.nginx-debian.html
sudo cp "$(dirname "$0")/../app/index.html" /var/www/html/index.html

# Mount point for the separate data volume + symlink the app reads from
sudo mkdir -p /production-data
sudo ln -sfn /production-data/orders.txt /var/www/html/orders.txt

echo "Done. Open http://<public-ip> - you should see 'Production data volume unavailable'."
