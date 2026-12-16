#!/bin/bash

set -e

echo "=========================================="
echo "     K3d Cluster and Argo CD Setup.       "
echo "=========================================="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Check if required tools are installed
echo -e "${YELLOW}Checking prerequisites...${NC}"
MISSING_TOOLS=false

if ! command -v docker &> /dev/null; then
    echo -e "${RED}✗ Docker is not installed${NC}"
    MISSING_TOOLS=true
fi

if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}✗ kubectl is not installed${NC}"
    MISSING_TOOLS=true
fi

if ! command -v k3d &> /dev/null; then
    echo -e "${RED}✗ k3d is not installed${NC}"
    MISSING_TOOLS=true
fi

if [ "$MISSING_TOOLS" = true ]; then
    echo ""
    echo -e "${RED}Missing required tools. Please run ./install-tools.sh first${NC}"
    exit 1
fi

echo -e "${GREEN}✓ All prerequisites are installed${NC}"
echo ""

# Delete existing cluster if it exists
echo -e "${YELLOW}[1/5] Setting up k3d cluster...${NC}"
if k3d cluster list | grep -q "iot-cluster"; then
    echo "Deleting existing cluster..."
    k3d cluster delete iot-cluster
fi

# Create k3d cluster with port mapping
echo "Creating k3d cluster..."
k3d cluster create iot-cluster \
    --port 8888:8888@loadbalancer \
    --wait

echo "Waiting for cluster to be ready..."
sleep 10

echo -e "${GREEN}k3d cluster created successfully${NC}"

echo -e "${YELLOW}[2/5] Installing Argo CD...${NC}"
kubectl create namespace argocd &> /dev/null || true
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

echo "Waiting for Argo CD to be ready..."
kubectl wait --for=condition=available --timeout=300s deployment/argocd-server -n argocd

echo -e "${GREEN}Argo CD installed successfully${NC}"

echo -e "${YELLOW}[3/5] Creating dev namespace...${NC}"
kubectl create namespace dev &> /dev/null || true

echo -e "${YELLOW}[4/5] Creating application configuration...${NC}"
kubectl apply -f ./confs/argocd-app.yaml -n argocd

echo "Waiting for ArgoCD to sync the application (this takes ~30 seconds)..."
sleep 30

echo "Waiting for application to be ready..."
kubectl wait --for=condition=available --timeout=120s deployment/wil-playground -n dev

echo -e "${GREEN}Application deployed successfully${NC}"

echo -e "${YELLOW}[5/5] Retrieving Argo CD credentials...${NC}"
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)

echo "Starting port-forward for application on port 8888..."
kubectl port-forward svc/argocd-server -n argocd 8080:443 --address 0.0.0.0 > /dev/null 2>&1 &

echo ""
echo "=========================================="
echo -e "${GREEN}Setup Complete!${NC}"
echo "=========================================="
echo ""
echo "Application Access:"
echo "  - Application URL: http://localhost:8888"
echo "  - Test command: curl http://localhost:8888"
echo ""
echo "Argo CD Access:"
echo "  - URL: https://178.128.175.149:8080"
echo "  - Username: admin"
echo "  - Password: $ARGOCD_PASSWORD"
echo ""
sleep 5

# Test the application
if curl -s http://localhost:8888/ | grep -q "v1"; then
    echo -e "${GREEN}✓ Application is responding correctly!${NC}"
    curl http://localhost:8888/
else
    echo -e "${YELLOW}⚠ Application might need more time to start. Try: curl http://localhost:8888/${NC}"
fi

echo ""
echo "Setup completed successfully!"