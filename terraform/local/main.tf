# A local virtual machine that plays the role of the production server.
# Everything on it is installed by cloud-init at first boot, so
# `terraform destroy && terraform apply` rebuilds it from nothing.

locals {
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
  kubeconfig     = "${path.module}/kubeconfig"
}

# Directory on the host where the disks of this environment live
resource "libvirt_pool" "this" {
  name = var.name
  type = "dir"

  target = {
    path = "/var/lib/libvirt/images/${var.name}"
  }

  create = {
    build     = true
    start     = true
    autostart = true
  }
}

# Read-only OS image, downloaded once
resource "libvirt_volume" "base" {
  name = "${var.name}-base.qcow2"
  pool = libvirt_pool.this.name

  target = {
    format = {
      type = "qcow2"
    }
  }

  create = {
    content = {
      url = var.base_image_url
    }
  }
}

# System disk: a copy-on-write layer over the base image
resource "libvirt_volume" "system" {
  name     = "${var.name}-system.qcow2"
  pool     = libvirt_pool.this.name
  capacity = var.disk_gib * 1024 * 1024 * 1024

  target = {
    format = {
      type = "qcow2"
    }
  }

  backing_store = {
    path = libvirt_volume.base.path
    format = {
      type = "qcow2"
    }
  }

  # A new OS image means a new server, not a patched disk
  lifecycle {
    replace_triggered_by = [libvirt_volume.base]
  }
}

# First-boot configuration, handed to the server as a small ISO
resource "libvirt_cloudinit_disk" "seed" {
  name = "${var.name}-cloudinit"

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    hostname       = var.name
    ssh_user       = var.ssh_user
    ssh_public_key = local.ssh_public_key
    ip_address     = var.ip_address
  })

  meta_data = <<-EOF
    instance-id: ${var.name}
    local-hostname: ${var.name}
  EOF

  network_config = <<-EOF
    version: 2
    ethernets:
      primary:
        match:
          name: "en*"
        addresses: [${var.ip_address}/24]
        routes:
          - to: default
            via: 192.168.122.1
        nameservers:
          addresses: [192.168.122.1]
  EOF
}

resource "libvirt_volume" "seed" {
  name = "${var.name}-cloudinit.iso"
  pool = libvirt_pool.this.name

  create = {
    content = {
      url = libvirt_cloudinit_disk.seed.path
    }
  }
}

resource "libvirt_domain" "server" {
  # The server is rebuilt together with its system disk
  lifecycle {
    replace_triggered_by = [libvirt_volume.system]
  }

  name        = var.name
  type        = "kvm"
  vcpu        = var.vcpu
  memory      = var.memory_mib
  memory_unit = "MiB"
  running     = true
  autostart   = true

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
  }

  # ACPI is how the guest discovers its PCI devices, the disk included;
  # without it the system never finds its root filesystem.
  features = {
    acpi = true
    apic = {}
  }

  # Expose the host CPU model to the guest
  cpu = {
    mode = "host-passthrough"
  }

  devices = {
    disks = [
      {
        source = {
          volume = {
            pool   = libvirt_volume.system.pool
            volume = libvirt_volume.system.name
          }
        }
        target = {
          dev = "vda"
          bus = "virtio"
        }
        driver = {
          type = "qcow2"
        }
      },
      {
        device = "cdrom"
        source = {
          volume = {
            pool   = libvirt_volume.seed.pool
            volume = libvirt_volume.seed.name
          }
        }
        target = {
          dev = "sda"
          bus = "sata"
        }
      },
    ]

    interfaces = [
      {
        type  = "network"
        model = { type = "virtio" }
        source = {
          network = {
            network = "default"
          }
        }
      },
    ]

    consoles = [
      {
        type = "pty"
        target = {
          type = "serial"
          port = 0
        }
      },
    ]
  }
}

# Waits until cloud-init has installed k3s, then saves a kubeconfig that
# points at the server address. Runs again whenever the server is replaced.
resource "terraform_data" "kubeconfig" {
  triggers_replace = [libvirt_domain.server.id]

  provisioner "local-exec" {
    command = "${path.module}/fetch-kubeconfig.sh"
    environment = {
      SERVER     = "${var.ssh_user}@${var.ip_address}"
      ADDRESS    = var.ip_address
      KUBECONFIG = local.kubeconfig
    }
  }
}
