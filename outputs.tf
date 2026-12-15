output "bastion_ips" {
  value = yandex_compute_instance.bastion[*].network_interface[0].nat_ip_address
}
output "app_private_ips" {
  value = yandex_compute_instance.app[*].network_interface[0].ip_address
}

# Таблица для рассылки: номер стенда -> адреса. Ключ студента N работает только на стенде N.
output "stands" {
  value = {
    for i in range(length(yandex_compute_instance.bastion)) :
    "netlab-${i + 1}" => {
      bastion = yandex_compute_instance.bastion[i].network_interface[0].nat_ip_address
      app     = yandex_compute_instance.app[i].network_interface[0].ip_address
    }
  }
}
