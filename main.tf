terraform {
  required_version = ">= 1.6"
  required_providers {
    yandex = { source = "yandex-cloud/yandex" }
  }
  # Хранилище состояния: по умолчанию локальное (один демо-стенд).
  # Для 15 стендов подключите удалённое хранилище: см. backend.tf.example.
}

provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.zone
}

locals {
  # Число стендов = число ключей: один стенд на один ключ.
  stand_count = length(var.ssh_public_keys)

  # cloud-config для стенда N: пользователь student с ключом студента N
  # (+ пользователь teacher с ключом преподавателя, если он задан).
  # Пользователь ubuntu из образа не создаётся, ключей на нём нет.
  user_data = [
    for key in var.ssh_public_keys : "#cloud-config\n${jsonencode({
      users = concat(
        [{
          name                = "student"
          shell               = "/bin/bash"
          lock_passwd         = true
          ssh_authorized_keys = [key]
        }],
        [for tk in compact([var.teacher_ssh_public_key]) : {
          name                = "teacher"
          shell               = "/bin/bash"
          lock_passwd         = true
          sudo                = "ALL=(ALL) NOPASSWD:ALL"
          ssh_authorized_keys = [tk]
        }]
      )
    })}"
  ]
}

data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2204-lts"
}

resource "yandex_vpc_network" "lab" {
  count = local.stand_count
  name  = "netlab-${count.index + 1}"
}

resource "yandex_vpc_subnet" "public" {
  count          = local.stand_count
  name           = "netlab-${count.index + 1}-public"
  zone           = var.zone
  network_id     = yandex_vpc_network.lab[count.index].id
  v4_cidr_blocks = ["10.10.1.0/24"]
}

resource "yandex_vpc_subnet" "private" {
  count          = local.stand_count
  name           = "netlab-${count.index + 1}-private"
  zone           = var.zone
  network_id     = yandex_vpc_network.lab[count.index].id
  v4_cidr_blocks = ["10.10.2.0/24"]
}

resource "yandex_vpc_security_group" "public" {
  count      = local.stand_count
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
  count      = local.stand_count
  name       = "netlab-${count.index + 1}-sg-private"
  network_id = yandex_vpc_network.lab[count.index].id

  # Базовое состояние: в приватный сегмент можно только по SSH из публичного.
  ingress {
    protocol          = "TCP"
    port              = 22
    security_group_id = yandex_vpc_security_group.public[count.index].id
  }

  # Правило студента применяет преподаватель: номер стенда добавляется
  # в rule_applied_stands, затем terraform apply. Студент SG не меняет.
  # Эталонное правило: источник — группа безопасности bastion,
  # направление — входящее, протокол TCP, порт 8080. Порт 8000 не открывается.
  dynamic "ingress" {
    for_each = contains(var.rule_applied_stands, count.index + 1) ? [1] : []
    content {
      description       = "Правило студента: TCP 8080 из публичного сегмента"
      protocol          = "TCP"
      port              = 8080
      security_group_id = yandex_vpc_security_group.public[count.index].id
    }
  }

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["10.10.0.0/16"]
  }
}

resource "yandex_compute_instance" "bastion" {
  count       = local.stand_count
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
    user-data = local.user_data[count.index]
  }
  labels = { project = "netlab", purpose = "teaching" }
}

resource "yandex_compute_instance" "app" {
  count       = local.stand_count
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
    user-data = local.user_data[count.index]
  }
  labels = { project = "netlab", purpose = "teaching" }
}
