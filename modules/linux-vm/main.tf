# =====================================================================
# Reusable Ubuntu VM module (vApp network + VM with cloud-init)
# =====================================================================
variable "org_name" {
  type = string
}

variable "vdc_name" {
  type = string
}

variable "vapp_id" {
  type = string
}

variable "network_name" {
  type = string
}

variable "vm_name" {
  type = string
}

variable "computer_name" {
  type = string
}

variable "ip" {
  type    = string
  default = null
}

variable "catalog_name" {
  type = string
}

variable "template_name" {
  description = "OVA template (e.g. Ubuntu 22.04/24.04 with cloud-init)"
  type        = string
}

variable "cpu" {
  type    = number
  default = 2
}

variable "memory_mb" {
  type    = number
  default = 4096
}

variable "disk_size_gb" {
  type    = number
  default = 40
}

variable "ssh_public_key" {
  type = string
}

variable "user_data" {
  description = "Cloud-init user-data (already rendered)"
  type        = string
}

resource "vcd_vapp_org_network" "net" {
  org              = var.org_name
  vdc              = var.vdc_name
  vapp_id          = var.vapp_id
  org_network_name = var.network_name
}

resource "vcd_vapp_vm" "vm" {
  org           = var.org_name
  vdc           = var.vdc_name
  vapp_id       = var.vapp_id
  name          = var.vm_name
  computer_name = var.computer_name

  catalog_name  = var.catalog_name
  template_name = var.template_name

  cpus                   = var.cpu
  memory                 = var.memory_mb
  cpu_hot_add_enabled    = true
  memory_hot_add_enabled = true

  override_template_disk {
    bus_type    = "SCSI"
    size_in_mb  = var.disk_size_gb * 1024
    bus_number  = 0
    unit_number = 0
  }

  network {
    type               = "org"
    name               = var.network_name
    ip_allocation_mode = var.ip != null ? "MANUAL" : "POOL"
    ip                 = var.ip
  }

  guest_properties = {
    "guestinfo.userdata"          = base64encode(var.user_data)
    "guestinfo.userdata.encoding" = "base64"
  }

  power_on = true

  depends_on = [vcd_vapp_org_network.net]
}

output "id" {
  value = vcd_vapp_vm.vm.id
}

output "ip" {
  value = var.ip != null ? var.ip : vcd_vapp_vm.vm.network[0].ip
}
