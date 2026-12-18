#!/usr/bin/env bash
set -euo pipefail

PROJECT="${1:-demo1}"

TF_DIR="./terraform-ec2"
ANSIBLE_DIR="./ansible_ec2"
BACKEND_FILE="${TF_DIR}/${PROJECT}.backend.hcl"
TFVARS_FILE="${TF_DIR}/${PROJECT}.tfvars"
KEY_FILE="${TF_DIR}/${PROJECT}-key.pem"
INVENTORY_FILE="${ANSIBLE_DIR}/inventory-${PROJECT}.ini"
PLAYBOOK_FILE="${ANSIBLE_DIR}/site.yml"

# Step 1: Create EC2 instance, key, and inventory with Terraform
terraform -chdir="$TF_DIR" init -reconfigure -backend-config="${PROJECT}.backend.hcl"
terraform -chdir="$TF_DIR" apply -auto-approve -var-file="${PROJECT}.tfvars"

EC2_IP="$(terraform -chdir="$TF_DIR" output -raw instance_public_ip)"
chmod 600 "$KEY_FILE"

# Step 2: Wait until SSH is ready on the new EC2 instance
echo "Waiting for SSH on ${EC2_IP}..."
for _ in $(seq 1 30); do
  if ssh -i "$KEY_FILE" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 "ubuntu@${EC2_IP}" true 2>/dev/null; then
    break
  fi
  sleep 5
done

# Step 3: Install Docker, Kind, kubectl, Helm (and Argo CD if enabled) via Ansible
ansible-playbook -i "$INVENTORY_FILE" "$PLAYBOOK_FILE"
