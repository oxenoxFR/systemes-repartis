#!/bin/bash
set -e
name=$1 host=$2 ip=$3
cd ~/VMs/oreade
mkdir -p $host && cd $host
qemu-img convert -O vdi ../debian-12-generic-amd64.qcow2 disk.vdi
VBoxManage modifymedium disk disk.vdi --resize 10240 >/dev/null
cat > meta-data <<M
instance-id: $host
local-hostname: $host
M
cat > network-config <<N
version: 2
ethernets:
  enp0s3: {dhcp4: true}
  enp0s8: {addresses: [$ip/24]}
N
cat > user-data <<U
#cloud-config
hostname: $host
manage_etc_hosts: false
timezone: Europe/Paris
keyboard: {layout: fr}
users:
  - name: sysops
    groups: [sudo]
    shell: /bin/bash
    sudo: "ALL=(ALL) NOPASSWD:ALL"
    lock_passwd: false
    plain_text_passwd: sysops
    ssh_authorized_keys: ["$(cat ~/.ssh/id_ed25519.pub)"]
  - name: oreade
    shell: /bin/bash
    lock_passwd: false
    plain_text_passwd: oreade
    ssh_authorized_keys: ["$(cat ~/.ssh/id_ed25519.pub)"]
ssh_pwauth: true
packages: [curl]
write_files:
  - path: /etc/hosts
    content: |
      127.0.0.1 localhost
      127.0.1.1 $host
      192.168.56.10 adm adm.oreade.lab
      192.168.56.11 n1 n1.oreade.lab
      192.168.56.12 n2 n2.oreade.lab
      192.168.56.100 www www.oreade.lab
U
xorriso -as mkisofs -quiet -o seed.iso -V cidata -J -r meta-data user-data network-config
VBoxManage createvm --name "$name" --ostype Debian_64 --register --basefolder ~/VMs/oreade/vbox >/dev/null
VBoxManage modifyvm "$name" --memory 1024 --cpus 1 --nic1 nat --nic2 hostonly --hostonlyadapter2 vboxnet0 \
  --graphicscontroller vmsvga --audio-enabled off --uart1 0x3F8 4 --uart-mode1 disconnected
VBoxManage storagectl "$name" --name SATA --add sata --portcount 2
VBoxManage storageattach "$name" --storagectl SATA --port 0 --type hdd --medium "$PWD/disk.vdi"
VBoxManage storageattach "$name" --storagectl SATA --port 1 --type dvddrive --medium "$PWD/seed.iso"
VBoxManage startvm "$name" --type headless
