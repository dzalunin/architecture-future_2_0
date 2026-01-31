terraform {
  required_providers {
    yandex = {
      source = "yandex-cloud/yandex"
    }
  }
  required_version = ">= 0.13"
}

provider "yandex" {
  zone = var.f2_availability_zone
}

data "yandex_compute_image" "this" {
  family = var.f2_vm_image_name
}

resource "yandex_vpc_network" "this" {
  name = var.f2_network_name
}

resource "yandex_vpc_subnet" "this" {
  name           = var.f2_subnet_name
  zone           = var.f2_availability_zone
  network_id     = yandex_vpc_network.this.id
  v4_cidr_blocks = var.f2_subnet_cidr
}

resource "yandex_compute_disk" "this" {
  name     = "${var.f2_vm_name}-disk"
  type     = "network-ssd"
  zone     = var.f2_availability_zone
  size     = var.f2_vm_disk_size_gb
  image_id = data.yandex_compute_image.this.image_id
}

resource "yandex_compute_instance" "this" {
  name = var.f2_vm_name
  zone = var.f2_availability_zone

  resources {
    cores  = var.f2_vm_cores
    memory = var.f2_vm_ram_gb
  }

  boot_disk {
    disk_id = yandex_compute_disk.this.id
  }

  network_interface {
    subnet_id = yandex_vpc_subnet.this.id
    nat       = true
  }

  metadata = {
    user-data = "${file(var.f2_metadata)}"
  }

  labels = {
    project     = "future2"
    environment = "dev"
  }
}