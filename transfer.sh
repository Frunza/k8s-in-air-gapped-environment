#!/bin/sh

# Exit immediately if a simple command exits with a nonzero exit value
set -e


if [ -z ${SSH_USER} ]; then echo 'no SSH_USER was given! exiting...' && exit 2 ; fi
if [ -z ${SSH_HOST} ]; then echo 'no SSH_HOST was given! exiting...' && exit 2 ; fi
if [ -z ${WORK_DIR} ]; then echo 'no WORK_DIR was given! exiting...' && exit 2 ; fi

transferIfNeeded() {
    local LOCAL_FILE="$1"
    local REMOTE_PATH="$2"
    
    # Extract filename from local path
    local FILENAME=$(basename "${LOCAL_FILE}")
    local REMOTE_FILE="${REMOTE_PATH}/${FILENAME}"
    
    echo "Checking: ${LOCAL_FILE} -> ${REMOTE_FILE}"
    
    # Check if remote file exists
    if ssh ${SSH_USER}@${SSH_HOST} "[ -f '${REMOTE_FILE}' ]"; then
        echo "  Remote file already exists, skipping transfer."
        return 0
    else
        echo "  Remote file doesn't exist, transferring..."
        scp -p "${LOCAL_FILE}" ${SSH_USER}@${SSH_HOST}:"${REMOTE_FILE}"
        if [ $? -eq 0 ]; then
            echo "  Transfer completed successfully."
            return 0
        else
            echo "  Transfer failed!"
            return 1
        fi
    fi
}

ssh ${SSH_USER}@${SSH_HOST} "
    mkdir -p ${WORK_DIR}/temp
    mkdir -p ${WORK_DIR}/k3s
    mkdir -p ${WORK_DIR}/k8s-infrastructure
    mkdir -p ${WORK_DIR}/helm
    mkdir -p ${WORK_DIR}/scripts
    mkdir -p ${WORK_DIR}/testapp
"
if [ $? -ne 0 ]; then
    echo "Failed to create directories on remote machine"
    exit 1
fi

transferIfNeeded "k3s/k3s" "${WORK_DIR}/k3s"
transferIfNeeded "k3s/install.sh" "${WORK_DIR}/k3s"
transferIfNeeded "k3s/k3s-airgap-images-amd64.tar.zst" "${WORK_DIR}/k3s"

transferIfNeeded "k8s-infrastructure/metallb.yaml" "${WORK_DIR}/k8s-infrastructure"
transferIfNeeded "k8s-infrastructure/ingress-nginx.yaml" "${WORK_DIR}/k8s-infrastructure"
transferIfNeeded "k8s-infrastructure/metallb-ip-pool.yaml" "${WORK_DIR}/k8s-infrastructure"
transferIfNeeded "k8s-infrastructure/metallb-nginx-images.tar" "${WORK_DIR}/k8s-infrastructure"

transferIfNeeded "helm/helm-linux-amd64.tar.gz" "${WORK_DIR}/helm"

transferIfNeeded "scripts/setupk8s.sh" "${WORK_DIR}/scripts"
transferIfNeeded "scripts/setupTestApp.sh" "${WORK_DIR}/scripts"

transferIfNeeded "testapp/testapp.tar" "${WORK_DIR}/testapp/images"
transferIfNeeded "testapp/namespace.yaml" "${WORK_DIR}/testapp/yamls"
transferIfNeeded "testapp/deployment.yaml" "${WORK_DIR}/testapp/yamls"
transferIfNeeded "testapp/service.yaml" "${WORK_DIR}/testapp/yamls"
transferIfNeeded "testapp/ingress.yaml" "${WORK_DIR}/testapp/yamls"

# During development, you can force transfer some file as shown below:
# scp -p "scripts/setupk8s.sh" ${SSH_USER}@${SSH_HOST}:"${WORK_DIR}/scripts/setupk8s.sh"
