#!/bin/sh

# Exit immediately if a simple command exits with a nonzero exit value
set -e


K3S_VERSION="1.33.3"
K3S_IMAGES_VERSION="1.33.1"
mkdir -p k3s
cd k3s
# Download k3s airgap images
if [ ! -f "k3s-airgap-images-amd64.tar.zst" ]; then
    echo "Downloading k3s images ${K3S_IMAGES_VERSION}..."
    curl -L -o k3s-airgap-images-amd64.tar.zst "https://github.com/k3s-io/k3s/releases/download/v${K3S_IMAGES_VERSION}%2Bk3s1/k3s-airgap-images-amd64.tar.zst"
else
    echo "k3s images ${K3S_IMAGES_VERSION} already downloaded."
fi
# Download k3s binary
if [ ! -f "k3s" ]; then
    echo "Downloading k3s ${K3S_VERSION}..."
    curl -L -o k3s "https://github.com/k3s-io/k3s/releases/download/v${K3S_VERSION}%2Bk3s1/k3s"
else
    echo "k3s ${K3S_VERSION} already downloaded."
fi
# Download k3s install script
if [ ! -f "install.sh" ]; then
    echo "Downloading k3s install script..."
    curl -Lo install.sh https://get.k3s.io
else
    echo "k3s install script already downloaded."
fi
cd ..


METALLB_VERSION="0.14.5"
INGRESS_NGINX_VERSION="1.10.0"
INGRESS_NGINX_KUBE_WEBHOOK_VERSION="1.4.0"
mkdir k8s-infrastructure
cd k8s-infrastructure
# Download MetalLB YAML
if [ ! -f "metallb.yaml" ]; then
    echo "Downloading Metallb YAML..."
    curl -L -o metallb.yaml https://raw.githubusercontent.com/metallb/metallb/v${METALLB_VERSION}/config/manifests/metallb-native.yaml
else
    echo "Metallb YAML already downloaded."
fi
# Download Ingress-Nginx YAML
if [ ! -f "ingress-nginx.yaml" ]; then
    echo "Downloading Ingress-Nginx YAML..."
    curl -L -o ingress-nginx.yaml https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v${INGRESS_NGINX_VERSION}/deploy/static/provider/baremetal/deploy.yaml
    # Change NodePort to LoadBalancer because this template is for baremetal installations, which typically use LoadBalancer services
    sed -i 's/type: NodePort/type: LoadBalancer/' ingress-nginx.yaml
else
    echo "Ingress-Nginx YAML already downloaded."
fi
# Download MetalLB and Ingress-Nginx images
if [ ! -f "metallb-nginx-images.tar" ]; then
    echo "Downloading MetalLB and Ingress-Nginx images..."
    docker pull --platform linux/amd64 quay.io/metallb/controller:v${METALLB_VERSION}
    docker pull --platform linux/amd64 quay.io/metallb/speaker:v${METALLB_VERSION}
    docker pull --platform linux/amd64 registry.k8s.io/ingress-nginx/controller:v${INGRESS_NGINX_VERSION}
    docker pull --platform linux/amd64 registry.k8s.io/ingress-nginx/kube-webhook-certgen:v${INGRESS_NGINX_KUBE_WEBHOOK_VERSION}
    docker save quay.io/metallb/controller:v${METALLB_VERSION} -o metallb-controller.tar
    docker save quay.io/metallb/speaker:v${METALLB_VERSION} -o metallb-speaker.tar
    docker save registry.k8s.io/ingress-nginx/controller:v${INGRESS_NGINX_VERSION} -o nginx-controller.tar
    docker save registry.k8s.io/ingress-nginx/kube-webhook-certgen:v${INGRESS_NGINX_KUBE_WEBHOOK_VERSION} -o nginx-certgen.tar
    tar -cvf metallb-nginx-images.tar *.tar
else
    echo "MetalLB and Ingress-Nginx images already downloaded."
fi
cd ..


HELM_VERSION="3.15.1"
mkdir -p helm
cd helm
if [ ! -f "helm-linux-amd64.tar.gz" ]; then
    echo "Downloading Helm ${HELM_VERSION} for x86_64 (Ubuntu)..."
    wget -O helm-linux-amd64.tar.gz https://get.helm.sh/helm-v${HELM_VERSION}-linux-amd64.tar.gz
else
    echo "Helm already downloaded."
fi
cd ..


mkdir -p testapp
cd testapp
if [ ! -f "testapp.tar" ]; then
    echo "Downloading http-echo image..."
    docker pull --platform linux/amd64 hashicorp/http-echo:latest
    docker save hashicorp/http-echo:latest -o testapp.tar
else
    echo "Testing app images already downloaded."
fi
cd ..
