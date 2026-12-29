# #!/bin/bash
# set -e

# # grow disk so /home and /var have space
# growpart /dev/nvme0n1 4 || true
# lvextend -r -L +20G /dev/mapper/RootVG-homeVol || true
# lvextend -r -L +10G /dev/mapper/RootVG-varVol || true

# dnf install -y unzip tar git

# # AWS CLI v2 (skip if already present)
# if ! command -v aws >/dev/null 2>&1; then
#   curl -sSLo /tmp/awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip"
#   unzip -q /tmp/awscliv2.zip -d /tmp
#   /tmp/aws/install
# fi

# Docker
# dnf -y install dnf-plugins-core
# dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
# dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# systemctl enable --now docker
# usermod -aG docker ec2-user || true

# # kubectl (latest stable)
# KUBECTL_VERSION=$(curl -sSL https://dl.k8s.io/release/stable.txt)
# curl -sSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/amd64/kubectl"
# chmod +x /usr/local/bin/kubectl

# # eksctl (latest)
# curl -sSL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz" | tar -xz -C /tmp
# mv /tmp/eksctl /usr/local/bin/eksctl
# chmod +x /usr/local/bin/eksctl

# #helm
# curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
# chmod 700 get_helm.sh
# ./get_helm.sh

# #k9s
# curl -sS https://webinstall.dev/k9s | bash

# # make /usr/local/bin available for non-interactive SSH sessions too
# ln -sf /usr/local/bin/kubectl /usr/bin/kubectl
# ln -sf /usr/local/bin/eksctl /usr/bin/eksctl
# [ -x /usr/local/bin/aws ] && ln -sf /usr/local/bin/aws /usr/bin/aws || true




#################################################################################################################


#!/bin/bash
# Installs AWS CLI v2, Docker, kubectl, eksctl, Helm and k9s (x86_64)
# Supports Amazon Linux 2023, RHEL, Rocky, AlmaLinux, CentOS Stream
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run as root: sudo bash $0" >&2
  exit 1
fi

# root's PATH may not include /usr/local/bin
export PATH="$PATH:/usr/local/bin"

# Temporary working folder, removed on exit
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
cd "$TMP_DIR"

. /etc/os-release

# Base packages (curl is already present; installing it can conflict with curl-minimal)
dnf install -y unzip tar gzip git openssl

# # grow disk so /home and /var have space
growpart /dev/nvme0n1 4 || true
lvextend -r -L +20G /dev/mapper/RootVG-homeVol || true
lvextend -r -L +10G /dev/mapper/RootVG-varVol || true


# ---------- AWS CLI v2 ----------
if ! command -v aws >/dev/null 2>&1; then
  curl -fsSLo awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip"
  unzip -q awscliv2.zip
  ./aws/install
fi

# ---------- Docker ----------
if [ "$ID" = "amzn" ]; then
  # Docker's own repo does not support Amazon Linux
  dnf install -y docker

  # Docker Compose plugin
  mkdir -p /usr/local/lib/docker/cli-plugins
  curl -fsSLo /usr/local/lib/docker/cli-plugins/docker-compose \
    "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64"
  chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
else
  case "$ID" in
    rhel) DOCKER_OS=rhel ;;
    centos|rocky|almalinux) DOCKER_OS=centos ;;
    *) echo "Unsupported OS: $ID" >&2; exit 1 ;;
  esac
  dnf install -y dnf-plugins-core
  dnf config-manager --add-repo "https://download.docker.com/linux/$DOCKER_OS/docker-ce.repo"
  dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi

systemctl enable --now docker
if id ec2-user >/dev/null 2>&1; then
  usermod -aG docker ec2-user
fi

# ---------- kubectl (latest stable, checksum verified) ----------
KUBECTL_VERSION=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
curl -fsSLO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"
curl -fsSLO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl.sha256"
echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check
install -m 0755 kubectl /usr/local/bin/kubectl

# ---------- eksctl (latest) ----------
curl -fsSLO https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz
tar -xzf eksctl_Linux_amd64.tar.gz -C /tmp
install -m 0755 /tmp/eksctl /usr/local/bin/eksctl

# ---------- Helm 4 ----------
curl -fsSLo get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4
chmod 700 get_helm.sh
./get_helm.sh

# ---------- k9s (system-wide) ----------
curl -fsSL "https://github.com/derailed/k9s/releases/latest/download/k9s_Linux_amd64.tar.gz" | tar -xz -C "$TMP_DIR"
install -m 0755 k9s /usr/local/bin/k9s

# ---------- Links for non-interactive SSH sessions ----------
for tool in aws kubectl eksctl helm k9s; do
  if [ -x "/usr/local/bin/$tool" ]; then
    ln -sf "/usr/local/bin/$tool" "/usr/bin/$tool"
  fi
done

# ---------- Verify ----------
aws --version
docker --version
docker compose version
kubectl version --client
eksctl version
helm version
k9s version

echo "Setup complete. Log out and log in again to use docker without sudo."