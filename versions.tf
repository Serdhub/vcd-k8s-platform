# =====================================================================
# Tenant VMware Cloud Director - Kubernetes platform (CSE / TKGm)
# =====================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    vcd = {
      source  = "vmware/vcd"
      version = ">= 3.14.1"
    }
  }
}

provider "vcd" {
  user                 = var.vcd_user
  password             = var.vcd_password
  auth_type            = "integrated"
  token                = var.vcd_api_token != "" ? var.vcd_api_token : null
  url                  = var.vcd_url
  org                  = var.org_name
  vdc                  = var.vdc_name
  allow_unverified_ssl = var.vcd_allow_unverified_ssl
  max_retry_timeout    = 60
}
