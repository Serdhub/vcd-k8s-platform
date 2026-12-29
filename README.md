# Kubernetes platform on VMware Cloud Director (tenant)

Terraform stack for a VCD tenant with **two Kubernetes clusters** (CSE 4.2.x / TKGm),
NSX-T networking with **NAT and firewall**, a **bastion host**, **HAProxy**,
**monitoring**, **database**, **logging** and **CI/CD**.

## Architecture

```
Internet
   |
[ NSX-T Edge Gateway ]  SNAT / DNAT / Firewall
   |
   +-- net-services (192.168.10.0/24)
   |     bastion .10 | haproxy .11 | monitoring .12
   |     database .13 | logging .14 | cicd .15
   |
   +-- net-k8s-dev  (192.168.20.0/24)  -> "dev" cluster
   +-- net-k8s-prod (192.168.30.0/24)  -> "prod" cluster
```

## Prerequisites

1. **CSE 4.2.x installed** in VCD (CSE server, TKGm catalog with OVA, VM sizing
   policies `TKG small` / `TKG medium`).
2. A tenant user with the **Kubernetes Cluster Author** role and its
   **API token** (`vcd_api_token` or `vcd` CLI). For CSE 4.2.2+ do NOT use
   the system administrator.
3. An existing NSX-T edge gateway in the VDC with at least one usable external
   IP (`edge_public_ip`).
4. A tenant catalog with an **Ubuntu + cloud-init** template for service VMs.
5. Terraform >= 1.6.

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars
# fill in the values...

terraform init
terraform plan
terraform apply
```

Retrieve the kubeconfigs:

```bash
terraform output -json kubeconfig > kubeconfigs.json
```

## Apply phases

1. **First apply**: creates networks, DHCP, IP sets, security group, firewall,
   NAT, the vApp and the service VMs, then the two CSE clusters.
2. After the clusters are provisioned, retrieve the worker node IPs and
   update `k8s_ingress_nodes`, then run `terraform apply` again to regenerate
   the HAProxy configuration.
3. From the bastion: install the workloads in the clusters (ingress controller
   with NodePort 30080/30443, `kube-prometheus-stack`, Fluent Bit shipping to
   OpenSearch, GitLab runners, etc.).

## Components

| Component  | Where                        | Notes                                     |
|------------|------------------------------|-------------------------------------------|
| 2x K8s CSE | `net-k8s-dev`, `net-k8s-prod` | `vcd_cse_kubernetes_cluster`             |
| Bastion    | `net-services`               | SSH only from `admin_cidrs` (DNAT 2222)   |
| HAProxy    | `net-services`               | DNAT 80/443 -> NodePort 30080/30443       |
| Monitoring | `net-services`               | Prometheus + Grafana (DNAT 8443)          |
| Database   | `net-services`               | PostgreSQL 16 (5432, K8s + bastion only)  |
| Logging    | `net-services`               | OpenSearch + Dashboards (DNAT 8444)       |
| CI/CD      | `net-services`               | GitLab CE (DNAT 8445, admins only)        |

## Security

- Default deny with logging on the edge gateway; minimal, targeted ALLOW rules.
- Operational UIs (Grafana/Kibana/GitLab) reachable only from `admin_cidrs`.
- Secrets passed via sensitive variables: in production use TF_VAR_* from
  Vault or another secret manager, never commit `terraform.tfvars`.
- Enable real HTTPS on the NodePorts (cert-manager) and TLS on OpenSearch
  (disabled here for PoC simplicity).

## Adaptation notes

- System app port profile names (`SSH`, `HTTP`, `HTTPS`, `DNS`, `NTP`),
  sizing policy names and the TKG OVA name must be aligned with your VCD.
- The `dhcp_server { mode = "EDGE" }` block requires provider 3.10+ and VCD
  10.4+: verify the version and the mode supported by your environment.
- Service VMs use static IPs (MANUAL); update `vm_ips` if the services
  subnet changes.
- The `clusters` map keys are `dev` and `prod`: if you add keys, also extend
  `locals.cluster_cidrs` in `k8s.tf`.
