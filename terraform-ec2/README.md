# Reusable EC2 template

This template creates one Ubuntu 24.04 x86-64 EC2 instance per Terraform state. Choose an x86-64-compatible instance type, a unique project name and a separate state key for each deployment. It expects a default VPC and usable default subnet in the EC2 region. It generates an SSH key and Ansible inventory for each project; the Ansible playbook installs Docker, swap, kubectl, Helm and Kind by default.

## Set up a project

1. Use Terraform 1.10 or later. Copy `project.tfvars.example` to a new file, such as `my-project.tfvars`. Set `project_name`, `aws_region`, and `my_ip` (your current public IPv4 address followed by `/32`). Choose an instance size and disk size for the workload. Optionally add application ports under `additional_ingress_rules`; only SSH is open by default. Opening a port to `0.0.0.0/0` exposes it to the internet.
2. Copy `project.backend.hcl.example` to `my-project.backend.hcl`. Enter an existing S3 bucket, its region, and a **unique** state key for this project. The bucket region can differ from the EC2 region. S3 backend settings cannot use Terraform variables, so they are supplied separately.
3. From this directory, initialize the backend with `terraform init -backend-config=my-project.backend.hcl`, review `terraform plan -var-file=my-project.tfvars`, then run `terraform apply -var-file=my-project.tfvars` only when ready to create chargeable resources.
4. Terraform outputs the generated inventory path. From a Linux environment with Ansible installed, use `ansible-playbook -i ../ansible_ec2/inventory-my-project.ini ../ansible_ec2/site.yml`. Replace `my-project` with your project name. Terraform and Ansible must run in the same environment because the inventory contains the absolute path to the generated PEM file. If Terraform runs on Windows and Ansible in WSL, adjust that path to its WSL equivalent and secure the PEM file permissions.

For another project, repeat with a different project name, variables file and S3 state key. Before switching backend configuration in the same working directory, run `terraform init -reconfigure -backend-config=other-project.backend.hcl`. Always select the matching variables file and inventory for the selected state. `-reconfigure` selects an existing state; it does not migrate state.

## Optional Ansible settings

The Kind cluster name defaults to the Terraform `project_name` from the generated inventory. Override it with `-e kind_cluster_name=another-name`. For a project that does not need Kubernetes tools, add `-e '{"install_kind": false, "install_kubectl": false, "install_helm": false}'` to the Ansible command. Set `install_docker` or `configure_swap` to `false` in the same way to skip Docker or the 2 GiB swap file. If Kind is enabled, Docker and kubectl must be installed, either by the playbook or separately.

### Optional Argo CD

Argo CD is off by default. To enable it for one project, copy `../ansible_ec2/project-vars.example.yml` to a project-specific Ansible variables file and set `install_argocd: true`. From this Terraform directory, pass the file when running the playbook, for example: `ansible-playbook -i ../ansible_ec2/inventory-my-project.ini ../ansible_ec2/site.yml -e @../ansible_ec2/my-project-vars.yml`. The file is for Ansible, not Terraform.

Argo CD requires kubectl and a reachable Kind cluster named by `kind_cluster_name`. Keep the Docker, kubectl and Kind options enabled, or provide those dependencies and the root user's Kind kubeconfig yourself. Helm is not required for this installation. The playbook applies the pinned upstream Argo CD manifests and waits for the server deployment; applying the manifests reports a change on each run. Changing `argocd_version` can upgrade Argo CD; review the upstream upgrade and compatibility guidance first. A small EC2 instance can run out of memory when running Kind and Argo CD alongside other workloads.

The Argo CD service is not exposed publicly. To access it, open an SSH connection from your computer with local port forwarding to the EC2 server: `ssh -i /path/to/project-key.pem -L 8080:127.0.0.1:8080 ubuntu@YOUR_EC2_PUBLIC_IP`. Inside that SSH session, start `kubectl --context kind-my-project -n argocd port-forward svc/argocd-server 8080:443` (replace `my-project` with the cluster name). Keep the session open and visit `https://localhost:8080` in your local browser. The default certificate is self-signed, so the browser will warn you; use a trusted certificate for production.

The initial username is `admin`. In a separate SSH session on the EC2 server, retrieve the initial password with `kubectl --context kind-my-project -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 --decode; echo`. Keep it private, change it after logging in, and delete the initial-password secret following the [Argo CD documentation](https://argo-cd.readthedocs.io/en/stable/getting_started/). This secret may no longer exist after password setup. The template does not install the Argo CD CLI.

## Security and existing deployments

- SSH is limited to `my_ip`. If your public IP changes, update it and apply the matching project configuration again. Application ports are independent of `my_ip`; update their CIDRs as needed too.
- The state contains the generated private key, even though it is marked sensitive. Enable bucket versioning and S3 Block Public Access, and limit access to trusted AWS identities. Encryption at rest does not prevent authorized readers from accessing the key. The Terraform identity needs bucket-list access, state-object access, and read/write/delete permissions on the corresponding `.tflock` object.
- Keep generated PEM files private. The `.gitignore` excludes new PEM, inventory and state files, but does not untrack files already committed.
- The project name must be unique for resources in the target account and region. Renaming a project changes resource names and generated paths and can cause replacement or loss of access. Review the plan before applying.
- If you already deployed the earlier hard-coded configuration, do not initialize it as a new project or apply blindly. Back up the existing state and review the plan: the new naming and network rules can replace resources or close ports. To preserve an existing state, use its original bucket, region and key in the backend file. When actually moving state to a different backend, use Terraform's state migration workflow rather than `-reconfigure`.