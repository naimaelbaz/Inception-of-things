#!/bin/bash

set -e

echo "=========================================="
echo "           Tools Installation             "
echo "=========================================="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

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

echo -e "${YELLOW}[3/3] Checking k3d installation...${NC}"
if ! command -v k3d &> /dev/null; then
    echo "Installing k3d..."
    curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
    echo -e "${GREEN}k3d installed${NC}"
else
    echo -e "${GREEN}k3d is already installed${NC}"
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
echo ""