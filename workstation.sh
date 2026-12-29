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



#################################################################################################

#!/bin/bash
set -euo pipefail

export HOME="${HOME:-/root}"

dnf install -y unzip tar git

# # grow disk so /home and /var have space
growpart /dev/nvme0n1 4 || true
lvextend -r -L +20G /dev/mapper/RootVG-homeVol || true
lvextend -r -L +10G /dev/mapper/RootVG-varVol || true



# AWS CLI v2
if ! command -v aws >/dev/null 2>&1; then
  curl -fsSLo /tmp/awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip"
  unzip -qo /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install --update
  rm -rf /tmp/awscliv2.zip /tmp/aws
fi

# Docker
dnf -y install dnf-plugins-core
dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker
usermod -aG docker ec2-user || true

# kubectl
if ! command -v kubectl >/dev/null 2>&1; then
  KUBECTL_VERSION=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
  curl -fsSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"
  chmod 0755 /usr/local/bin/kubectl
fi

# eksctl
if ! command -v eksctl >/dev/null 2>&1; then
  curl -fsSL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz" \
    | tar -xz -C /tmp eksctl
  install -m 0755 /tmp/eksctl /usr/local/bin/eksctl
  rm -f /tmp/eksctl
fi

# Helm
if ! command -v helm >/dev/null 2>&1; then
  curl -fsSL -o /tmp/get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
  chmod 0700 /tmp/get_helm.sh
  /tmp/get_helm.sh
  rm -f /tmp/get_helm.sh
fi

# k9s
if ! command -v k9s >/dev/null 2>&1; then
  K9S_VERSION=$(curl -fsSL https://api.github.com/repos/derailed/k9s/releases/latest \
    | sed -n 's/.*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1)
  [ -n "$K9S_VERSION" ]
  curl -fsSL "https://github.com/derailed/k9s/releases/download/${K9S_VERSION}/k9s_Linux_amd64.tar.gz" \
    | tar -xz -C /tmp k9s
  install -m 0755 /tmp/k9s /usr/local/bin/k9s
  rm -f /tmp/k9s
fi

for bin in kubectl eksctl aws k9s; do
  [ -x "/usr/local/bin/$bin" ] && ln -sf "/usr/local/bin/$bin" "/usr/bin/$bin"
done