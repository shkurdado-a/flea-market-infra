terraform {
  required_version = ">= 1.9"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9"
    }
  }
}

# The local libvirt daemon: the "cloud" of this environment is this machine.
provider "libvirt" {
  uri = "qemu:///system"
}
