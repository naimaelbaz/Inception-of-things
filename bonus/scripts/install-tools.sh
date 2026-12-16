#!/bin/bash

set -e

echo "=========================================="
echo "           Tools Installation             "
echo "=========================================="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Install Docker if not present
echo -e "${YELLOW}[1/3] Checking Docker installation...${NC}"
if ! command -v docker &> /dev/null; then
    echo "Installing Docker..."
    curl -fsSL https://get.docker.com -o get-docker.sh
    sudo sh get-docker.sh
    sudo usermod -aG docker $USER
    rm get-docker.sh
    echo -e "${GREEN}Docker installed${NC}"
    echo "⚠ You may need to log out and back in for group changes to take effect."
else
    echo -e "${GREEN}Docker is already installed${NC}"
fi

# Install kubectl if not present
echo -e "${YELLOW}[2/3] Checking kubectl installation...${NC}"
if ! command -v kubectl &> /dev/null; then
    echo "Installing kubectl..."
    curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
    sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
    rm kubectl
    echo -e "${GREEN}kubectl installed${NC}"
else
    echo -e "${GREEN}kubectl is already installed${NC}"
fi

# Install k3d if not present
echo -e "${YELLOW}[3/3] Checking k3d installation...${NC}"
if ! command -v k3d &> /dev/null; then
    echo "Installing k3d..."
    curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
    echo -e "${GREEN}k3d installed${NC}"
else
    echo -e "${GREEN}k3d is already installed${NC}"
fi

# Install Helm if not present
echo -e "${YELLOW}[4/5] Checking Helm installation...${NC}"
if ! command -v helm &> /dev/null; then
    echo "Installing Helm..."
    curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
    echo -e "${GREEN}Helm installed${NC}"
else
    echo -e "${GREEN}Helm is already installed${NC}"
fi

# Install Git if not present
echo -e "${YELLOW}[5/5] Checking Git installation...${NC}"
if ! command -v git &> /dev/null; then
    echo "Installing Git..."
    sudo apt-get update
    sudo apt-get install -y git
    echo -e "${GREEN}Git installed${NC}"
else
    echo -e "${GREEN}Git is already installed${NC}"
fi

echo ""
echo "=========================================="
echo -e "${GREEN}Tools Installation Complete!${NC}"
echo "=========================================="
echo ""
echo "Installed tools:"
echo "  ✓ Docker"
echo "  ✓ kubectl"
echo "  ✓ k3d"
echo "  ✓ Helm"
echo "  ✓ Git"
echo ""
echo "Note: GitLab will be deployed as a container in Kubernetes (not installed locally)"
echo ""