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

# # kubectl (latest stable)
# KUBECTL_VERSION=$(curl -sSL https://dl.k8s.io/release/stable.txt)
# curl -sSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/amd64/kubectl"
# chmod +x /usr/local/bin/kubectl

# # eksctl (latest)
# curl -sSL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz" | tar -xz -C /tmp
# mv /tmp/eksctl /usr/local/bin/eksctl
# chmod +x /usr/local/bin/eksctl

# # make /usr/local/bin available for non-interactive SSH sessions too
# ln -sf /usr/local/bin/kubectl /usr/bin/kubectl
# ln -sf /usr/local/bin/eksctl /usr/bin/eksctl
# [ -x /usr/local/bin/aws ] && ln -sf /usr/local/bin/aws /usr/bin/aws || true

######################################################
#!/bin/bash
# user_data (runs as root). Rendered by templatefile(); only eksctl_version and kubectl_minor are Terraform variables.
set -euo pipefail

EKSCTL_VERSION="${eksctl_version}"
KUBECTL_MINOR="${kubectl_minor}"

retry() { for i in 1 2 3 4 5; do "$@" && return 0; echo "retry $i: $*"; sleep 10; done; return 1; }

. /etc/os-release

# ---------- base tools + docker ----------

# # grow disk so /home and /var have space
growpart /dev/nvme0n1 4 || true
lvextend -r -L +20G /dev/mapper/RootVG-homeVol || true
lvextend -r -L +10G /dev/mapper/RootVG-varVol || true



retry dnf install -y unzip tar git
if [ "$ID" = "amzn" ]; then
  retry dnf install -y docker
else
  retry dnf install -y dnf-plugins-core
  dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
  retry dnf install -y docker-ce docker-ce-cli containerd.io --allowerasing
fi
systemctl enable --now docker
usermod -aG docker ec2-user

# ---------- AWS CLI v2 (skip if already present) ----------
if ! command -v aws >/dev/null 2>&1; then
  retry curl -fsSL --retry 5 -o /tmp/awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip"
  unzip -q -o /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install --update
fi

# ---------- kubectl: same minor version as the cluster (falls back to stable) ----------
if [ -n "$KUBECTL_MINOR" ]; then
  KUBECTL_VERSION=$(curl -fsSL --retry 5 "https://dl.k8s.io/release/stable-$KUBECTL_MINOR.txt")
else
  KUBECTL_VERSION=$(curl -fsSL --retry 5 https://dl.k8s.io/release/stable.txt)
fi
curl -fsSL --retry 5 -o /usr/local/bin/kubectl "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/amd64/kubectl"
chmod +x /usr/local/bin/kubectl

# ---------- eksctl ----------
if [ "$EKSCTL_VERSION" = "latest" ]; then
  EKSCTL_URL="https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz"
else
  EKSCTL_URL="https://github.com/eksctl-io/eksctl/releases/download/v$EKSCTL_VERSION/eksctl_Linux_amd64.tar.gz"
fi
curl -fsSL --retry 5 "$EKSCTL_URL" | tar -xz -C /tmp eksctl
mv /tmp/eksctl /usr/local/bin/eksctl
chmod +x /usr/local/bin/eksctl

# make tools available for non-interactive SSH sessions too
ln -sf /usr/local/bin/kubectl /usr/bin/kubectl
ln -sf /usr/local/bin/eksctl /usr/bin/eksctl
[ -x /usr/local/bin/aws ] && ln -sf /usr/local/bin/aws /usr/bin/aws || true