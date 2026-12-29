resource "google_compute_network" "app" {
  name                    = "transfer-trace-vpc"
  auto_create_subnetworks = false
  depends_on              = [time_sleep.api_propagation]
}

resource "google_compute_subnetwork" "app" {
  name          = "transfer-trace-subnet"
  ip_cidr_range = var.subnet_cidr
  region        = var.region
  network       = google_compute_network.app.id
}

resource "google_compute_global_address" "private_services" {
  name          = "transfer-trace-private-services"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = var.private_service_cidr_prefix_length
  network       = google_compute_network.app.id
}

resource "google_service_networking_connection" "private_services" {
  network                 = google_compute_network.app.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_services.name]
  depends_on              = [time_sleep.api_propagation]
}

resource "google_compute_firewall" "http" {
  name          = "transfer-trace-allow-http"
  network       = google_compute_network.app.name
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["transfer-trace-app"]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}

resource "google_compute_firewall" "iap_ssh" {
  name          = "transfer-trace-allow-iap-ssh"
  network       = google_compute_network.app.name
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["transfer-trace-app"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_firewall" "https" {
  name          = "transfer-trace-allow-https"
  network       = google_compute_network.app.name
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["transfer-trace-app"]

  allow {
    protocol = "tcp"
    ports    = ["443"]
  }
}
