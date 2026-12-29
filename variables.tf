# =====================================================================
# VMware Cloud Director tenant connection credentials
# =====================================================================
variable "vcd_url" {
  description = "VMware Cloud Director API URL (e.g. https://vcd.example.com/api)"
  type        = string
}

variable "vcd_user" {
  description = "Tenant user with the Kubernetes Cluster Author role (for CSE 4.2.x do NOT use the system administrator)"
  type        = string
  default     = ""
}

variable "vcd_password" {
  description = "Password of the tenant user"
  type        = string
  default     = ""
  sensitive   = true
}

variable "vcd_api_token" {
  description = "API token as an alternative to user/password (optional)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "vcd_allow_unverified_ssl" {
  description = "Accept self-signed TLS certificates from VCD"
  type        = bool
  default     = false
}

variable "org_name" {
  description = "Name of the tenant organization"
  type        = string
}

variable "vdc_name" {
  description = "Name of the Virtual Data Center (Org VDC)"
  type        = string
}

# =====================================================================
# Existing network infrastructure
# =====================================================================
variable "external_network_name" {
  description = "Name of the NSX-T external (provider) network backing the edge gateway"
  type        = string
}

variable "edge_gateway_name" {
  description = "Name of the existing NSX-T edge gateway in the VDC"
  type        = string
}

variable "edge_public_ip" {
  description = "Public (or uplink) IP used for SNAT and DNAT on the edge gateway"
  type        = string
}

variable "admin_cidrs" {
  description = "Administrator source CIDRs (office/VPN) allowed to reach the bastion"
  type        = list(string)
  default     = ["203.0.113.0/24"]
}

# =====================================================================
# Catalogs, templates and policies for the CSE clusters
# =====================================================================
variable "tkg_catalog_org" {
  description = "Organization sharing the TKG catalog (usually the provider's 'solutions' org)"
  type        = string
}

variable "tkg_catalog_name" {
  description = "Name of the catalog containing the TKGm OVAs"
  type        = string
  default     = "tkgm_catalog"
}

variable "kubernetes_template_name" {
  description = "Name of the Kubernetes OVA in the TKG catalog"
  type        = string
  default     = "ubuntu-2204-kube-v1.30.2+vmware.1-tkg.1-00b380629c7a9c10afaaa9df46ba2283"
}

variable "sizing_policy_name" {
  description = "VM Sizing Policy created during CSE installation (e.g. 'TKG small')"
  type        = string
  default     = "TKG small"
}

variable "storage_profile_name" {
  description = "VDC storage profile used for nodes and PVs"
  type        = string
  default     = "*"
}

variable "api_token_file" {
  description = "Local path to the API token file generated with 'vcd_api_token' / vcd CLI, owned by the user with the Kubernetes Cluster Author role"
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key injected into CSE clusters and service VMs"
  type        = string
}

variable "cse_version" {
  description = "CSE version installed in VCD"
  type        = string
  default     = "4.2.3"
}

# =====================================================================
# Parameters of the two Kubernetes clusters
# =====================================================================
variable "clusters" {
  description = "Configuration of the two Kubernetes clusters (dedicated subnet and node sizing)"
  type = map(object({
    network_cidr       = string
    control_plane_size = string
    cp_count           = number
    worker_count       = number
    worker_sizing      = string
  }))
  default = {
    dev = {
      network_cidr       = "192.168.20.0/24"
      control_plane_size = "TKG small"
      cp_count           = 1
      worker_count       = 3
      worker_sizing      = "TKG small"
    }
    prod = {
      network_cidr       = "192.168.30.0/24"
      control_plane_size = "TKG small"
      cp_count           = 3
      worker_count       = 5
      worker_sizing      = "TKG medium"
    }
  }
}

# =====================================================================
# Static IPs of the service VMs (services subnet 192.168.10.0/24)
# =====================================================================
variable "services_network_cidr" {
  type    = string
  default = "192.168.10.0/24"
}

variable "vm_ips" {
  description = "Static IPs assigned to the service VMs"
  type        = map(string)
  default = {
    bastion    = "192.168.10.10"
    haproxy    = "192.168.10.11"
    monitoring = "192.168.10.12"
    database   = "192.168.10.13"
    logging    = "192.168.10.14"
    cicd       = "192.168.10.15"
  }
}

# =====================================================================
# External ports (DNAT on the edge gateway)
# =====================================================================
variable "external_ports" {
  description = "External ports exposed on the public IP (DNAT)"
  type        = map(number)
  default = {
    ssh_bastion = 2222
    http        = 80
    https       = 443
    grafana     = 8443
    kibana      = 8444
    gitlab      = 8445
  }
}

# =====================================================================
# Application credentials used in the VM cloud-init
# =====================================================================
variable "db_admin_password" {
  type      = string
  sensitive = true
}

variable "grafana_admin_password" {
  type      = string
  sensitive = true
}

variable "gitlab_root_password" {
  type      = string
  sensitive = true
}

variable "opensearch_initial_password" {
  type      = string
  sensitive = true
}

# IPs of the cluster ingress nodes (fill in after the clusters are
# created and re-run apply to update the HAProxy configuration)
variable "k8s_ingress_nodes" {
  description = "Map of cluster -> worker node IPs used by HAProxy as NodePort backends"
  type        = map(list(string))
  default = {
    dev  = ["192.168.20.10"]
    prod = ["192.168.30.10"]
  }
}

# =====================================================================
# Service VMs (catalog and Ubuntu cloud-init template)
# =====================================================================
variable "vm_catalog_name" {
  description = "Tenant catalog containing the Ubuntu template for service VMs"
  type        = string
}

variable "vm_template_name" {
  description = "Ubuntu OVA template name (e.g. 'ubuntu-2404-cloudinit')"
  type        = string
}

variable "vm_sizing" {
  description = "Service VM sizes (CPU / RAM MB / disk GB)"
  type = map(object({
    cpu  = number
    mem  = number
    disk = number
  }))
  default = {
    bastion    = { cpu = 2, mem = 4096,  disk = 40 }
    haproxy    = { cpu = 2, mem = 4096,  disk = 40 }
    monitoring = { cpu = 4, mem = 8192,  disk = 100 }
    database   = { cpu = 4, mem = 8192,  disk = 200 }
    logging    = { cpu = 4, mem = 12288, disk = 200 }
    cicd       = { cpu = 4, mem = 12288, disk = 150 }
  }
}
