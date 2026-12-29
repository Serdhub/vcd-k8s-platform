# Platform Kubernetes su VMware Cloud Director (tenant)

Stack Terraform per un tenant VCD con **due cluster Kubernetes** (CSE 4.2.x / TKGm),
rete NSX-T con **NAT e firewall**, **bastion host**, **HAProxy**, **monitoring**,
**database**, **logging** e **CI/CD**.

## Architettura

```
Internet
   |
[ Edge Gateway NSX-T ]  SNAT / DNAT / Firewall
   |
   +-- net-services (192.168.10.0/24)
   |     bastion .10 | haproxy .11 | monitoring .12
   |     database .13 | logging .14 | cicd .15
   |
   +-- net-k8s-dev  (192.168.20.0/24)  -> cluster "dev"
   +-- net-k8s-prod (192.168.30.0/24)  -> cluster "prod"
```

## Prerequisiti

1. **CSE 4.2.x installato** nel VCD (server CSE, catalogo TKGm con OVA, VM sizing
   policy `TKG small` / `TKG medium`).
2. Un utente del tenant con ruolo **Kubernetes Cluster Author** e relativo
   **API token** (`vcd_api_token` o CLI `vcd`). Per CSE 4.2.2+ NON usare
   l'admin di sistema.
3. Edge gateway NSX-T esistente nel VDC con almeno un IP esterno utilizzabile
   (`edge_public_ip`).
4. Catalogo tenant con un template **Ubuntu + cloud-init** per le VM di servizio.
5. Terraform >= 1.6.

## Uso

```bash
cp terraform.tfvars.example terraform.tfvars
# compilare i valori...

terraform init
terraform plan
terraform apply
```

Recuperare i kubeconfig:

```bash
terraform output -json kubeconfig > kubeconfigs.json
```

## Fasi di apply

1. **Primo apply**: crea reti, DHCP, IP set, security group, firewall, NAT,
   vApp e VM di servizio, poi i due cluster CSE.
2. Dopo il provisioning dei cluster, recuperare gli IP dei nodi worker e
   aggiornare `k8s_ingress_nodes`, quindi rilanciare `terraform apply` per
   rigenerare la configurazione di HAProxy.
3. Da bastion: installare i workload nei cluster (ingress controller con
   NodePort 30080/30443, `kube-prometheus-stack`, Fluent Bit verso
   OpenSearch, runner GitLab, ecc.).

## Componenti

| Componente | Dove                         | Note                                     |
|------------|------------------------------|------------------------------------------|
| 2x K8s CSE | `net-k8s-dev`, `net-k8s-prod` | `vcd_cse_kubernetes_cluster`            |
| Bastion    | `net-services`               | SSH solo da `admin_cidrs` (DNAT 2222)    |
| HAProxy    | `net-services`               | DNAT 80/443 -> NodePort 30080/30443      |
| Monitoring | `net-services`               | Prometheus + Grafana (DNAT 8443)         |
| Database   | `net-services`               | PostgreSQL 16 (5432, solo K8s + bastion) |
| Logging    | `net-services`               | OpenSearch + Dashboards (DNAT 8444)      |
| CI/CD      | `net-services`               | GitLab CE (DNAT 8445, solo admin)        |

## Sicurezza

- Default deny con log sull'edge gateway; regole ALLOW minime e mirate.
- Interfacce operative (Grafana/Kibana/GitLab) raggiungibili solo da `admin_cidrs`.
- Segreti passati via variabili sensibili: in produzione usare TF_VAR_* da
  Vault o altro gestore segreti, non `terraform.tfvars` committato.
- Abilitare HTTPS reale sui NodePort (cert-manager) e TLS su OpenSearch
  (qui disabilitato per semplicità PoC).

## Note di adattamento

- I nomi dei profili porta di sistema (`SSH`, `HTTP`, `HTTPS`, `DNS`, `NTP`),
  le sizing policy e il nome dell'OVA TKG vanno allineati al proprio VCD.
- Il blocco `dhcp_server { mode = "EDGE" }` richiede provider 3.10+ e VCD
  10.4+: verificare la versione e la modalità supportata dal proprio ambiente.
- Le VM di servizio usano IP statici (MANUAL); modificare `vm_ips` se la
  subnet dei servizi cambia.
- Le chiavi della mappa `clusters` sono `dev` e `prod`: se si aggiungono
  chiavi, estendere anche `locals.cluster_cidrs` in `k8s.tf`.
