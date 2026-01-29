# Диаграмма автоматизации развёртывания

![Deployment Diagram](./diagram.png)

## **Алгоритм работы:**

### **1: Инфраструктура (Terraform)**
1. **Запуск из рабочей станции:** `terraform apply`
2. **Создание сети:** VPC > Public Subnet
3. **Создание диска:** Boot Disk (network-ssd) с образом ОС
4. **Развертывание ВМ:** Compute Instance с указанными ресурсами (vCPU/RAM)
5. **Начальная настройка:** cloud-init применяет user-data при первом запуске

### **2: Конфигурация (Ansible)**
6. **Триггер CI/CD:** После успешного создания ВМ
7. **Подключение к ВМ:** `Ansible` устанавливает SSH-соединение
8. **Настройка стека:** Установка и конфигурация требуемого ПО
9. **Запуск приложений:** Запуск контейнеров и сервисов

## **Ключевые особенности:**
- **Идемпотентность:** `Terraform` и `Ansible` обеспечивают повторяемость
- **Автоматизация:** CI/CD координирует весь процесс
- **Последовательность:** Сначала инфраструктура, потом приложения

# Обоснование конфигурации инфраструктуры

# Обоснование конфигурации инфраструктуры

## Общий подход

Инфраструктура разворачивается в Yandex Cloud с использованием Terraform и декларативного подхода Infrastructure as Code (IaC). Основная цель конфигурации — подготовка базовой инфраструктуры для развертывания Kubernetes-кластера (master и worker ноды) с возможностью дальнейшего масштабирования.

Terraform используется как единый инструмент управления инфраструктурой, что позволяет обеспечить воспроизводимость окружения, прозрачность изменений и автоматизацию жизненного цикла ресурсов.

---

## Выбор вычислительных ресурсов (Virtual Machine)

### Назначение VM
Виртуальные машины используются как:
- **control plane (master) нода Kubernetes**,  
- **worker ноды Kubernetes**.

Конфигурация подбиралась для dev окружения с учётом требований Kubernetes.
Ссылка на официальные требования:  
https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/#before-you-begin

### Параметры ВМ
- **CPU:** 4 vCPU  
- **RAM:** 16 GB  
- **Disk:** 100 GB `network-ssd-nonreplicated`  
- **Платформа:** standard-v1  

### Обоснование параметров

#### CPU и RAM

Выбранные параметры соответствуют официальным требованиям Kubernetes для установки через `kubeadm`:

- достаточный объём ресурсов для:
  - kube-apiserver,
  - etcd,
  - controller-manager,
  - scheduler,
  - kubelet и container runtime;
- возможность размещения рабочих нагрузок (pods) без деградации control plane;
- запас по ресурсам для dev / test и начального production-сценария.

#### Дисковая подсистема
- **Тип диска:** `network-ssd-nonreplicated`
- **Размер:** 100 GB

Причины выбора:
- высокая производительность ввода-вывода, критичная для:
  - etcd,
  - container images,
  - логов и volumes;
- отсутствие репликации снижает задержки и стоимость;
- объём 200 GB обеспечивает запас для:
  - образов контейнеров,
  - persistent volumes,
  - логирования и системных данных Kubernetes.

## Сетевые настройки

### VPC и Subnet
- отдельная VPC для Kubernetes-кластера;
- subnet с адресным пространством `10.10.0.0/24`;
- размещение в одной зоне доступности (`ru-central1-b`) для упрощения начальной конфигурации.

Выделенная сеть:
- изолирует кластер от других проектов;
- упрощает настройку сетевых политик и маршрутизации;
- позволяет в дальнейшем добавить private subnet или multi-AZ архитектуру.

## NAT и внешний доступ

Для сетевого интерфейса виртуальных машин включён `nat = true`.

Это необходимо для:
- установки Kubernetes-компонентов и контейнеров из публичных репозиториев;
- обновления ОС и пакетов;
- административного доступа по SSH.

В production-сценариях данный подход может быть заменён на:
- bastion host,
- private subnet + NAT Gateway,
- ограничение egress-трафика через firewall rules.

## Использование cloud-init и metadata

Для первичной настройки ВМ используется `cloud-init` через параметр `metadata.user-data`.

Это позволяет:
- автоматически создавать пользователей;
- настраивать SSH-доступ по ключам;
- отключать парольную аутентификацию;
- подготовить ноды к установке Kubernetes без ручных действий.

## Обоснование декларативного подхода

Terraform использует декларативную модель, в которой описывается желаемое состояние инфраструктуры, а не последовательность шагов.

Преимущества:
- автоматическое управление зависимостями ресурсов;
- безопасное планирование изменений (`terraform plan`);
- единый источник правды для инфраструктуры.

## Преимущества Infrastructure as Code (IaC)

Использование IaC обеспечивает:

### Воспроизводимость
- одинаковая инфраструктура для всех окружений;
- конфигурация хранится в Git;
- минимизация ручных изменений.

### Масштабируемость
- добавление worker-нод выполняется изменением конфигурации;
- возможен переход к multi-node и multi-AZ архитектуре;
- параметры выносятся в variables и переиспользуются.

### Прозрачность и контроль
- история изменений инфраструктуры;
- упрощённый аудит и code review;
- документация инфраструктуры в виде кода.

# Terraform

## Настройка окружения

* Задание параметров аутентификации для провайдера YC

```sh
export YC_TOKEN=$(yc iam create-token --impersonate-service-account-id <идентификатор_сервисного_аккаунта>)
export YC_CLOUD_ID=$(yc config get cloud-id)
export YC_FOLDER_ID=$(yc config get folder-id)
```

* Указываем зеркало YC для скачивания провайдеров

```sh
vi ~/.terraformrc

provider_installation {
  network_mirror {
    url = "https://terraform-mirror.yandexcloud.net/"
    include = ["registry.terraform.io/*/*"]
  }
  direct {
    exclude = ["registry.terraform.io/*/*"]
  }
}
```

## Работа в terraform

* Инициализация проекта, скачивание провайдеров

```sh
terraform init

Initializing the backend...
Initializing provider plugins...
- Finding latest version of yandex-cloud/yandex...
- Installing yandex-cloud/yandex v0.181.0...
- Installed yandex-cloud/yandex v0.181.0 (unauthenticated)
Terraform has created a lock file .terraform.lock.hcl to record the provider
selections it made above. Include this file in your version control repository
so that Terraform can guarantee to make the same selections by default when
you run "terraform init" in the future.
```

* Проверка синтаксиса

```sh
terraform validate
Success! The configuration is valid.
```

* Применение конфигурации
```sh
terraform apply
data.yandex_compute_image.vm_image: Reading...
data.yandex_compute_image.vm_image: Read complete after 0s [id=fd883rif8e2s2nqkskao]

Changes to Outputs:
  + vm_image_id = "fd883rif8e2s2nqkskao"

You can apply this plan to save these new output values to the Terraform state, without changing any real infrastructure.

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes
```

* Просмотр output переменных

```sh
terraform output
vm_image_id = "fd883rif8e2s2nqkskao"
```

* Подготовка провижн скрипта

```sh
mkdir -p ~/yc/future2
vi  ~/yc/future2/metadata.yml

#cloud-config
datasource:
  Ec2:
    strict_id: false
ssh_pwauth: no
users:
- name: yc
  sudo: 'ALL=(ALL) NOPASSWD:ALL'
  shell: /bin/bash
  ssh_authorized_keys:
  - ssh-ed25519 AAAAC3---XVm
```

## Развертывание инфраструктуры проекта

* Применяем конфигурацию

```sh
task4$ terraform apply
data.yandex_compute_image.this: Reading...
data.yandex_compute_image.this: Read complete after 1s [id=fd883rif8e2s2nqkskao]

Terraform used the selected providers to generate the following execution plan. Resource actions are indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # yandex_compute_disk.this will be created
  + resource "yandex_compute_disk" "this" {
      + block_size  = 4096
      + created_at  = (known after apply)
      + folder_id   = (known after apply)
      + id          = (known after apply)
      + image_id    = "fd883rif8e2s2nqkskao"
      + name        = "future2-platform-dev-disk"
      + product_ids = (known after apply)
      + size        = 100
      + status      = (known after apply)
      + type        = "network-ssd"
      + zone        = "ru-central1-b"

      + disk_placement_policy (known after apply)

      + hardware_generation (known after apply)
    }

  # yandex_compute_instance.this will be created
  + resource "yandex_compute_instance" "this" {
      + created_at                = (known after apply)
      + folder_id                 = (known after apply)
      + fqdn                      = (known after apply)
      + gpu_cluster_id            = (known after apply)
      + hardware_generation       = (known after apply)
      + hostname                  = (known after apply)
      + id                        = (known after apply)
      + labels                    = {
          + "environment" = "dev"
          + "project"     = "future2"
        }
      + maintenance_grace_period  = (known after apply)
      + maintenance_policy        = (known after apply)
      + metadata                  = {
          + "user-data" = <<-EOT
                #cloud-config
                datasource:
                  Ec2:
                    strict_id: false
                ssh_pwauth: no
                users:
                - name: yc
                  sudo: 'ALL=(ALL) NOPASSWD:ALL'
                  shell: /bin/bash
                  ssh_authorized_keys:
                  - ssh-ed25519 AAAA----xXVm
            EOT
        }
      + name                      = "future2-platform-dev"
      + network_acceleration_type = "standard"
      + platform_id               = "standard-v1"
      + status                    = (known after apply)
      + zone                      = "ru-central1-b"

      + boot_disk {
          + auto_delete = true
          + device_name = (known after apply)
          + disk_id     = (known after apply)
          + mode        = (known after apply)

          + initialize_params (known after apply)
        }

      + metadata_options (known after apply)

      + network_interface {
          + index          = (known after apply)
          + ip_address     = (known after apply)
          + ipv4           = true
          + ipv6           = (known after apply)
          + ipv6_address   = (known after apply)
          + mac_address    = (known after apply)
          + nat            = true
          + nat_ip_address = (known after apply)
          + nat_ip_version = (known after apply)
          + subnet_id      = (known after apply)
        }

      + placement_policy (known after apply)

      + resources {
          + core_fraction = 100
          + cores         = 4
          + memory        = 16
        }

      + scheduling_policy (known after apply)
    }

  # yandex_vpc_network.this will be created
  + resource "yandex_vpc_network" "this" {
      + created_at                = (known after apply)
      + default_security_group_id = (known after apply)
      + folder_id                 = (known after apply)
      + id                        = (known after apply)
      + labels                    = (known after apply)
      + name                      = "future2-vpc"
      + subnet_ids                = (known after apply)
    }

  # yandex_vpc_subnet.this will be created
  + resource "yandex_vpc_subnet" "this" {
      + created_at     = (known after apply)
      + folder_id      = (known after apply)
      + id             = (known after apply)
      + labels         = (known after apply)
      + name           = "future2-public-subnet"
      + network_id     = (known after apply)
      + v4_cidr_blocks = [
          + "10.10.0.0/24",
        ]
      + v6_cidr_blocks = (known after apply)
      + zone           = "ru-central1-b"
    }

Plan: 4 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + network_id             = (known after apply)
  + subnet_id              = (known after apply)
  + vm_external_ip_address = (known after apply)
  + vm_image_id            = "fd883rif8e2s2nqkskao"
  + vm_internal_ip_address = (known after apply)
  + vm_name                = "future2-platform-dev"

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

yandex_vpc_network.this: Creating...
yandex_compute_disk.this: Creating...
yandex_vpc_network.this: Creation complete after 3s [id=enpci7hql1tsdgvkh4c1]
yandex_vpc_subnet.this: Creating...
yandex_vpc_subnet.this: Creation complete after 1s [id=e2lll21c2r38fde4nqvq]
yandex_compute_disk.this: Creation complete after 7s [id=epdsklk8b1chvh9sukv7]
yandex_compute_instance.this: Creating...
yandex_compute_instance.this: Still creating... [00m10s elapsed]
yandex_compute_instance.this: Still creating... [00m20s elapsed]
yandex_compute_instance.this: Still creating... [00m30s elapsed]
yandex_compute_instance.this: Creation complete after 40s [id=epdiompfdasjumkplqk3]

Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:

network_id = "enpci7hql1tsdgvkh4c1"
subnet_id = "e2lll21c2r38fde4nqvq"
vm_external_ip_address = "178.154.193.217"
vm_image_id = "fd883rif8e2s2nqkskao"
vm_internal_ip_address = "10.10.0.11"
vm_name = "future2-platform-dev"
```

* Проверяем, что машинка поднялась и доступна

```sh
ssh yc@178.154.193.217 -i ~/.ssh/yc_ed25519

yc@epdiompfdasjumkplqk3:~$ ip a
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host 
       valid_lft forever preferred_lft forever
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc mq state UP group default qlen 1000
    link/ether d0:0d:12:c5:b2:f6 brd ff:ff:ff:ff:ff:ff
    altname enp7s0
    inet 10.10.0.11/24 metric 100 brd 10.10.0.255 scope global dynamic eth0
       valid_lft 4294967018sec preferred_lft 4294967018sec
    inet6 fe80::d20d:12ff:fec5:b2f6/64 scope link 
       valid_lft forever preferred_lft forever
```

## Удаление инфраструктуры проекта

* Удаляем инфраструктуру кодга она уже не нужна

```sh
terraform destroy

data.yandex_compute_image.this: Reading...
yandex_vpc_network.this: Refreshing state... [id=enpci7hql1tsdgvkh4c1]
data.yandex_compute_image.this: Read complete after 0s [id=fd883rif8e2s2nqkskao]
yandex_compute_disk.this: Refreshing state... [id=epdsklk8b1chvh9sukv7]
yandex_vpc_subnet.this: Refreshing state... [id=e2lll21c2r38fde4nqvq]
yandex_compute_instance.this: Refreshing state... [id=epdiompfdasjumkplqk3]

Terraform used the selected providers to generate the following execution plan. Resource actions are indicated with the following symbols:
  - destroy

Terraform will perform the following actions:

  # yandex_compute_disk.this will be destroyed
  - resource "yandex_compute_disk" "this" {
      - block_size  = 4096 -> null
      - created_at  = "2026-01-29T08:50:50Z" -> null
      - folder_id   = "b1g3q0n3s04dfef5gsq2" -> null
      - id          = "epdsklk8b1chvh9sukv7" -> null
      - image_id    = "fd883rif8e2s2nqkskao" -> null
      - labels      = {} -> null
      - name        = "future2-platform-dev-disk" -> null
      - product_ids = [
          - "f2e76jr3r0ps9so1fj09",
        ] -> null
      - size        = 100 -> null
      - status      = "ready" -> null
      - type        = "network-ssd" -> null
      - zone        = "ru-central1-b" -> null
        # (2 unchanged attributes hidden)

      - disk_placement_policy {
            # (1 unchanged attribute hidden)
        }

      - hardware_generation {
          - legacy_features {
              - pci_topology = "PCI_TOPOLOGY_V2" -> null
            }
        }
    }

  # yandex_compute_instance.this will be destroyed
  - resource "yandex_compute_instance" "this" {
      - created_at                = "2026-01-29T08:50:57Z" -> null
      - folder_id                 = "b1g3q0n3s04dfef5gsq2" -> null
      - fqdn                      = "epdiompfdasjumkplqk3.auto.internal" -> null
      - hardware_generation       = [
          - {
              - generation2_features = []
              - legacy_features      = [
                  - {
                      - pci_topology = "PCI_TOPOLOGY_V2"
                    },
                ]
            },
        ] -> null
      - id                        = "epdiompfdasjumkplqk3" -> null
      - labels                    = {
          - "environment" = "dev"
          - "project"     = "future2"
        } -> null
      - metadata                  = {
          - "user-data" = <<-EOT
                #cloud-config
                datasource:
                  Ec2:
                    strict_id: false
                ssh_pwauth: no
                users:
                - name: yc
                  sudo: 'ALL=(ALL) NOPASSWD:ALL'
                  shell: /bin/bash
                  ssh_authorized_keys:
                  - ssh-ed25519 AAAAC----VxXVm
            EOT
        } -> null
      - name                      = "future2-platform-dev" -> null
      - network_acceleration_type = "standard" -> null
      - platform_id               = "standard-v1" -> null
      - status                    = "running" -> null
      - zone                      = "ru-central1-b" -> null
        # (5 unchanged attributes hidden)

      - boot_disk {
          - auto_delete = true -> null
          - device_name = "epdsklk8b1chvh9sukv7" -> null
          - disk_id     = "epdsklk8b1chvh9sukv7" -> null
          - mode        = "READ_WRITE" -> null

          - initialize_params {
              - block_size  = 4096 -> null
              - image_id    = "fd883rif8e2s2nqkskao" -> null
              - name        = "future2-platform-dev-disk" -> null
              - size        = 100 -> null
              - type        = "network-ssd" -> null
                # (3 unchanged attributes hidden)
            }
        }

      - metadata_options {
          - aws_v1_http_endpoint = 1 -> null
          - aws_v1_http_token    = 2 -> null
          - gce_http_endpoint    = 1 -> null
          - gce_http_token       = 1 -> null
        }

      - network_interface {
          - index              = 0 -> null
          - ip_address         = "10.10.0.11" -> null
          - ipv4               = true -> null
          - ipv6               = false -> null
          - mac_address        = "d0:0d:12:c5:b2:f6" -> null
          - nat                = true -> null
          - nat_ip_address     = "178.154.193.217" -> null
          - nat_ip_version     = "IPV4" -> null
          - security_group_ids = [] -> null
          - subnet_id          = "e2lll21c2r38fde4nqvq" -> null
            # (1 unchanged attribute hidden)
        }

      - placement_policy {
          - host_affinity_rules       = [] -> null
          - placement_group_partition = 0 -> null
            # (1 unchanged attribute hidden)
        }

      - resources {
          - core_fraction = 100 -> null
          - cores         = 4 -> null
          - gpus          = 0 -> null
          - memory        = 16 -> null
        }

      - scheduling_policy {
          - preemptible = false -> null
        }
    }

  # yandex_vpc_network.this will be destroyed
  - resource "yandex_vpc_network" "this" {
      - created_at                = "2026-01-29T08:50:50Z" -> null
      - default_security_group_id = "enpo6o3stgqoiu6shbuk" -> null
      - folder_id                 = "b1g3q0n3s04dfef5gsq2" -> null
      - id                        = "enpci7hql1tsdgvkh4c1" -> null
      - labels                    = {} -> null
      - name                      = "future2-vpc" -> null
      - subnet_ids                = [
          - "e2lll21c2r38fde4nqvq",
        ] -> null
        # (1 unchanged attribute hidden)
    }

  # yandex_vpc_subnet.this will be destroyed
  - resource "yandex_vpc_subnet" "this" {
      - created_at     = "2026-01-29T08:50:53Z" -> null
      - folder_id      = "b1g3q0n3s04dfef5gsq2" -> null
      - id             = "e2lll21c2r38fde4nqvq" -> null
      - labels         = {} -> null
      - name           = "future2-public-subnet" -> null
      - network_id     = "enpci7hql1tsdgvkh4c1" -> null
      - v4_cidr_blocks = [
          - "10.10.0.0/24",
        ] -> null
      - v6_cidr_blocks = [] -> null
      - zone           = "ru-central1-b" -> null
        # (2 unchanged attributes hidden)
    }

Plan: 0 to add, 0 to change, 4 to destroy.

Changes to Outputs:
  - network_id             = "enpci7hql1tsdgvkh4c1" -> null
  - subnet_id              = "e2lll21c2r38fde4nqvq" -> null
  - vm_external_ip_address = "178.154.193.217" -> null
  - vm_image_id            = "fd883rif8e2s2nqkskao" -> null
  - vm_internal_ip_address = "10.10.0.11" -> null
  - vm_name                = "future2-platform-dev" -> null

Do you really want to destroy all resources?
  Terraform will destroy all your managed infrastructure, as shown above.
  There is no undo. Only 'yes' will be accepted to confirm.

  Enter a value: yes

yandex_compute_instance.this: Destroying... [id=epdiompfdasjumkplqk3]
yandex_compute_instance.this: Still destroying... [id=epdiompfdasjumkplqk3, 00m10s elapsed]
yandex_compute_instance.this: Still destroying... [id=epdiompfdasjumkplqk3, 00m20s elapsed]
yandex_compute_instance.this: Still destroying... [id=epdiompfdasjumkplqk3, 00m30s elapsed]
yandex_compute_instance.this: Destruction complete after 37s
yandex_vpc_subnet.this: Destroying... [id=e2lll21c2r38fde4nqvq]
yandex_compute_disk.this: Destroying... [id=epdsklk8b1chvh9sukv7]
yandex_compute_disk.this: Destruction complete after 0s
yandex_vpc_subnet.this: Destruction complete after 3s
yandex_vpc_network.this: Destroying... [id=enpci7hql1tsdgvkh4c1]
yandex_vpc_network.this: Destruction complete after 1s

Destroy complete! Resources: 4 destroyed.
```