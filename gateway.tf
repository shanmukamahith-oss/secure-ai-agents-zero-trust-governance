# Standalone reference for the private attachment and gateway.
# Use in a separate Terraform root if you already have a VPC and subnet.
variable "project_id" { type = string }
variable "region" { type = string }
variable "subnet_id" { type = string }
variable "gateway_name" { default = "gateway-egress" }

terraform {
  required_providers {
    google      = { source = "hashicorp/google" }
    google-beta = { source = "hashicorp/google-beta" }
  }
}

resource "google_compute_network_attachment" "services" {
  project               = var.project_id
  name                  = "${var.gateway_name}-services-na"
  region                = var.region
  connection_preference = "ACCEPT_AUTOMATIC"
  subnetworks           = [var.subnet_id]
}

resource "google_network_services_agent_gateway" "edge" {
  provider   = google-beta
  name       = var.gateway_name
  project    = var.project_id
  location   = var.region
  registries = ["//agentregistry.googleapis.com/projects/${var.project_id}/locations/${var.region}"]
  google_managed {
    governed_access_path = "AGENT_TO_ANYWHERE"
  }
  network_config {
    egress {
      network_attachment = google_compute_network_attachment.services.id
    }
  }
}
