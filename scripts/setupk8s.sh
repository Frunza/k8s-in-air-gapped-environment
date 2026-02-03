#!/bin/sh

# Exit immediately if a simple command exits with a nonzero exit value
set -e


if [ -z ${WORK_DIR} ]; then echo 'no WORK_DIR was given! exiting...' && exit 2 ; fi

# -----------Setup containerd image paths to point to mounted storage-----------

# Create containerd storage directories if they don't exist
sudo mkdir -p ${WORK_DIR}/containerd-storage/io.containerd.snapshotter.v1.overlayfs
sudo mkdir -p ${WORK_DIR}/containerd-storage/io.containerd.content.v1.content
sudo mkdir -p /var/lib/rancher/k3s/agent/containerd/io.containerd.snapshotter.v1.overlayfs
sudo mkdir -p /var/lib/rancher/k3s/agent/containerd/io.containerd.content.v1.content

# Setup bind mounts (if not already mounted)
if ! mountpoint -q /var/lib/rancher/k3s/agent/containerd/io.containerd.snapshotter.v1.overlayfs; then
    sudo mount --bind ${WORK_DIR}/containerd-storage/io.containerd.snapshotter.v1.overlayfs /var/lib/rancher/k3s/agent/containerd/io.containerd.snapshotter.v1.overlayfs
fi
if ! mountpoint -q /var/lib/rancher/k3s/agent/containerd/io.containerd.content.v1.content; then
    sudo mount --bind ${WORK_DIR}/containerd-storage/io.containerd.content.v1.content /var/lib/rancher/k3s/agent/containerd/io.containerd.content.v1.content
fi

# Make persistent (only if not in fstab)
if ! grep -q "containerd.snapshotter" /etc/fstab; then
    echo "${WORK_DIR}/containerd-storage/io.containerd.snapshotter.v1.overlayfs /var/lib/rancher/k3s/agent/containerd/io.containerd.snapshotter.v1.overlayfs none bind 0 0" | sudo tee -a /etc/fstab
fi
if ! grep -q "containerd.content" /etc/fstab; then
    echo "${WORK_DIR}/containerd-storage/io.containerd.content.v1.content /var/lib/rancher/k3s/agent/containerd/io.containerd.content.v1.content none bind 0 0" | sudo tee -a /etc/fstab
fi

# -----------Setup k3s-----------

sudo mkdir -p /var/lib/rancher/k3s/agent/images/

if [ ! -f "/var/lib/rancher/k3s/agent/images/k3s-airgap-images-amd64.tar.zst" ]; then
    echo "Copying k3s airgap images..."
    sudo cp ${WORK_DIR}/k3s/k3s-airgap-images-amd64.tar.zst /var/lib/rancher/k3s/agent/images/
fi

if [ ! -f "/usr/local/bin/k3s" ]; then
    echo "Copying k3s binary..."
    sudo cp ${WORK_DIR}/k3s/k3s /usr/local/bin/k3s
    sudo chmod +x /usr/local/bin/k3s
fi

if [ ! -f "/etc/systemd/system/k3s.service" ]; then
    echo "Installing k3s..."
    sudo chmod +x ${WORK_DIR}/k3s/install.sh
    sudo INSTALL_K3S_SKIP_DOWNLOAD=true K3S_KUBECONFIG_MODE="644" ${WORK_DIR}/k3s/install.sh --disable traefik --disable metrics-server
    sudo chmod 600 /etc/rancher/k3s/k3s.yaml
fi

if [ ! systemctl is-active k3s >/dev/null 2>&1 ]; then
    echo "Starting k3s service..."
    sudo systemctl start k3s
fi

RUNNING_PODS=$(kubectl get pods -A --no-headers 2>/dev/null | grep -c "Running" || true)
if [ "$RUNNING_PODS" -lt 2 ]; then
    echo "Waiting for k3s pods to start (sleeping 10 seconds)..."
    sleep 10
    RUNNING_PODS=$(kubectl get pods -A --no-headers 2>/dev/null | grep -c "Running" || true)
fi
if [ "$RUNNING_PODS" -lt 2 ]; then
    echo "Less than 2 pods are running. Pods status:"
    kubectl get pods -A
    echo "Exiting script..."
    exit 1
fi

if [ -z "$(kubectl get sc 2>/dev/null | grep 'local-path')" ]; then
    echo "local-path' storage class not found"
    exit 1
fi

# -----------Setup Helm-----------

command -v helm >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "Setup Helm..."
    tar -zxvf ${WORK_DIR}/helm/helm-v3.15.1-linux-amd64.tar.gz -C ${WORK_DIR}/helm/
    sudo cp ${WORK_DIR}/helm/linux-amd64/helm /usr/local/bin/
    sudo chmod +x /usr/local/bin/helm
fi

if [ -f "/etc/rancher/k3s/k3s.yaml" ]; then
    mkdir -p ~/.kube
    sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
    sudo chown $(whoami):$(whoami) ~/.kube/config
    chmod 600 ~/.kube/config
    export KUBECONFIG=~/.kube/config
fi

helm list --all-namespaces >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "Helm is not working correctly"
    exit 1
fi

# -----------Setup k8s infrastructure-----------

if [ ! -f "${WORK_DIR}/k8s-infrastructure/metallb-controller.tar" ]; then
    echo "Extracting k8s infrastructure images..."
    tar -xvf ${WORK_DIR}/temp/metallb-nginx-images.tar -C ${WORK_DIR}/k8s-infrastructure
fi

if ! sudo ctr -n k8s.io images ls | grep -q "quay.io/metallb/controller:v0.14.5"; then
    echo "Importing k8s infrastructure images ..."
    for f in "${WORK_DIR}/k8s-infrastructure"/*.tar; do 
        echo "Importing: $(basename "$f")"
        sudo TMPDIR=${WORK_DIR}/temp ctr -n k8s.io images import "$f"
    done
fi

kubectl apply -f "${WORK_DIR}/k8s-infrastructure/metallb.yaml" >/dev/null 2>&1
kubectl apply -f "${WORK_DIR}/k8s-infrastructure/ingress-nginx.yaml" >/dev/null 2>&1
kubectl apply -f "${WORK_DIR}/k8s-infrastructure/metallb-ip-pool.yaml" >/dev/null 2>&1
