resource "google_compute_address" "app" {
  name       = "transfer-trace-ip"
  region     = var.region
  depends_on = [time_sleep.api_propagation]
}

resource "google_service_account" "vm" {
  account_id   = "transfer-trace-vm"
  display_name = "Transfer Trace VM"
  depends_on   = [time_sleep.api_propagation]
}

resource "google_compute_instance" "app" {
  name         = var.vm_name
  machine_type = var.vm_machine_type
  zone         = var.zone
  tags         = ["transfer-trace-app"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = var.vm_boot_disk_size_gb
      type  = "pd-balanced"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.app.id

    access_config {
      nat_ip = google_compute_address.app.address
    }
  }

  metadata = {
    enable-oslogin = "TRUE"
  }

  metadata_startup_script = file("${path.module}/scripts/install-docker.sh")

  service_account {
    email  = google_service_account.vm.email
    scopes = ["cloud-platform"]
  }
}
