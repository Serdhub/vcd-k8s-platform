# =====================================================================
# Credenziali e connessione al tenant VMware Cloud Director
# =====================================================================
variable "vcd_url" {
  description = "URL API di VMware Cloud Director (es. https://vcd.example.com/api)"
  type        = string
}

variable "vcd_user" {
  description = "Utente del tenant con ruolo Kubernetes Cluster Author (per CSE 4.2.x NON usare l'admin di sistema)"
  type        = string
  default     = ""
}

variable "vcd_password" {
  description = "Password dell'utente tenant"
  type        = string
  default     = ""
  sensitive   = true
}

variable "vcd_api_token" {
  description = "Token API alternativo a user/password (opzionale)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "vcd_allow_unverified_ssl" {
  description = "Accetta certificati TLS self-signed del VCD"
  type        = bool
  default     = false
}

variable "org_name" {
  description = "Nome dell'organizzazione tenant"
  type        = string
}

variable "vdc_name" {
  description = "Nome del Virtual Data Center (Org VDC)"
  type        = string
}

# =====================================================================
# Infrastruttura di rete esistente
# =====================================================================
variable "external_network_name" {
  description = "Nome della rete esterna NSX-T (provider) a cui agganciare l'edge gateway"
  type        = string
}

variable "edge_gateway_name" {
  description = "Nome dell'edge gateway NSX-T esistente nel VDC"
  type        = string
}

variable "edge_public_ip" {
  description = "IP pubblico (o IP di uplink) usato per SNAT e DNAT sull'edge gateway"
  type        = string
}

variable "admin_cidrs" {
  description = "CIDR di provenienza degli amministratori (ufficio/VPN) per l'accesso al bastion"
  type        = list(string)
  default     = ["203.0.113.0/24"]
}

# =====================================================================
# Cataloghi, template e policy per i cluster CSE
# =====================================================================
variable "tkg_catalog_org" {
  description = "Organizzazione che condivide il catalogo TKG (di solito la org 'solutions' del provider)"
  type        = string
}

variable "tkg_catalog_name" {
  description = "Nome del catalogo contenente le OVA TKGm"
  type        = string
  default     = "tkgm_catalog"
}

variable "kubernetes_template_name" {
  description = "Nome dell'OVA Kubernetes nel catalogo TKG"
  type        = string
  default     = "ubuntu-2204-kube-v1.30.2+vmware.1-tkg.1-00b380629c7a9c10afaaa9df46ba2283"
}

variable "sizing_policy_name" {
  description = "VM Sizing Policy creata durante l'installazione di CSE (es. 'TKG small')"
  type        = string
  default     = "TKG small"
}

variable "storage_profile_name" {
  description = "Storage profile del VDC da usare per nodi e PV"
  type        = string
  default     = "*"
}

variable "api_token_file" {
  description = "Path locale del file di API token generato con 'vcd_api_token' / vcd CLI, appartenente all'utente con ruolo Kubernetes Cluster Author"
  type        = string
}

variable "ssh_public_key" {
  description = "Chiave pubblica SSH iniettata su cluster CSE e VM di servizio"
  type        = string
}

variable "cse_version" {
  description = "Versione di CSE installata nel VCD"
  type        = string
  default     = "4.2.3"
}

# =====================================================================
# Parametri dei due cluster Kubernetes
# =====================================================================
variable "clusters" {
  description = "Configurazione dei due cluster Kubernetes (nome rete subnet dedicata e dimensione nodi)"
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
# IP statici delle VM di servizio (subnet servizi 192.168.10.0/24)
# =====================================================================
variable "services_network_cidr" {
  type    = string
  default = "192.168.10.0/24"
}

variable "vm_ips" {
  description = "IP statici assegnati alle VM di servizio"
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
# Porte esterne (DNAT sull'edge gateway)
# =====================================================================
variable "external_ports" {
  description = "Porte esterne esposte sull'IP pubblico (DNAT)"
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
# Credenziali applicative usate nel cloud-init delle VM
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

# IP degli ingress dei due cluster (da compilare dopo la creazione dei
# cluster e rilanciare apply per aggiornare la config di HAProxy)
variable "k8s_ingress_nodes" {
  description = "Mappa cluster -> IP dei nodi worker usati da HAProxy come backend NodePort"
  type        = map(list(string))
  default = {
    dev  = ["192.168.20.10"]
    prod = ["192.168.30.10"]
  }
}

# =====================================================================
# VM di servizio (catalogo e template Ubuntu con cloud-init)
# =====================================================================
variable "vm_catalog_name" {
  description = "Catalogo del tenant con il template Ubuntu per le VM di servizio"
  type        = string
}

variable "vm_template_name" {
  description = "Nome del template OVA Ubuntu (es. 'ubuntu-2404-cloudinit')"
  type        = string
}

variable "vm_sizing" {
  description = "Dimensioni (cpu / RAM MB / disco GB) delle VM di servizio"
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
