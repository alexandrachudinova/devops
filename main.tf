terraform {
  required_version = ">= 1.6"
  required_providers {
    yandex = { source = "yandex-cloud/yandex" }
  }
  backend "s3" {
    endpoints = { s3 = "https://storage.yandexcloud.net" }
    bucket    = "netlab-tfstate-CHANGE-ME"
    key       = "netlab/terraform.tfstate"
    region    = "ru-central1"

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
  }
}

provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.zone
}

data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2204-lts"
}

resource "yandex_vpc_network" "lab" {
  count = var.stand_count
  name  = "netlab-${count.index + 1}"
}

resource "yandex_vpc_subnet" "public" {
  count          = var.stand_count
  name           = "netlab-${count.index + 1}-public"
  zone           = var.zone
  network_id     = yandex_vpc_network.lab[count.index].id
  v4_cidr_blocks = ["10.10.1.0/24"]
}

resource "yandex_vpc_subnet" "private" {
  count          = var.stand_count
  name           = "netlab-${count.index + 1}-private"
  zone           = var.zone
  network_id     = yandex_vpc_network.lab[count.index].id
  v4_cidr_blocks = ["10.10.2.0/24"]
}

resource "yandex_vpc_security_group" "public" {
  count      = var.stand_count
  name       = "netlab-${count.index + 1}-sg-public"
  network_id = yandex_vpc_network.lab[count.index].id

  ingress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = var.allowed_ssh_cidr
  }
  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "private" {
  count      = var.stand_count
  name       = "netlab-${count.index + 1}-sg-private"
  network_id = yandex_vpc_network.lab[count.index].id

  # Базовое состояние: в приватный сегмент можно только по SSH из публичного.
  # Остальные правила студент добавляет сам в ходе задания.
  ingress {
    protocol          = "TCP"
    port              = 22
    security_group_id = yandex_vpc_security_group.public[count.index].id
  }
  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["10.10.0.0/16"]
  }
}

resource "yandex_compute_instance" "bastion" {
  count       = var.stand_count
  name        = "netlab-${count.index + 1}-bastion"
  platform_id = "standard-v3"

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 10
    }
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.public[count.index].id
    security_group_ids = [yandex_vpc_security_group.public[count.index].id]
    nat                = true
  }
  scheduling_policy {
    preemptible = true
  }
  metadata = {
    ssh-keys = "student:${var.ssh_public_key}"
  }
  labels = { project = "netlab", purpose = "teaching" }
}

resource "yandex_compute_instance" "app" {
  count       = var.stand_count
  name        = "netlab-${count.index + 1}-app"
  platform_id = "standard-v3"

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 10
    }
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.private[count.index].id
    security_group_ids = [yandex_vpc_security_group.private[count.index].id]
    nat                = false
  }
  scheduling_policy {
    preemptible = true
  }
  metadata = {
    ssh-keys = "student:${var.ssh_public_key}"
  }
  labels = { project = "netlab", purpose = "teaching" }
}
