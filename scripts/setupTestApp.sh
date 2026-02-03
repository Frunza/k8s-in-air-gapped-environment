#!/bin/sh

# Exit immediately if a simple command exits with a nonzero exit value
set -e


if [ -z ${WORK_DIR} ]; then echo 'no WORK_DIR was given! exiting...' && exit 2 ; fi

# Because we know that the images of the testing application are http-echo:latest from docker hub, we can check if they are already imported
sudo ctr -n k8s.io images ls | grep -q "docker.io/hashicorp/http-echo:latest"
if [ $? -ne 0 ]; then
    echo "Importing testing application images ..."
    sudo TMPDIR=${WORK_DIR}/temp ctr -n k8s.io images import "${WORK_DIR}/testapp/testapp.tar"
fi

kubectl apply -f ${WORK_DIR}/testapp/namespace.yaml >/dev/null 2>&1
kubectl apply -f ${WORK_DIR}/testapp/deployment.yaml >/dev/null 2>&1
kubectl apply -f ${WORK_DIR}/testapp/service.yaml >/dev/null 2>&1
kubectl apply -f ${WORK_DIR}/testapp/ingress.yaml >/dev/null 2>&1
