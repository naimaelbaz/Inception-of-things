#!/bin/bash

set -e

echo "=========================================="
echo "     K3d Cluster and Argo CD Setup.       "
echo "=========================================="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

DROPLET_IP=$(curl -s ifconfig.me)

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

if ! command -v helm &> /dev/null; then
    echo -e "${RED}✗ Helm is not installed${NC}"
    MISSING_TOOLS=true
fi

if [ "$MISSING_TOOLS" = true ]; then
    echo ""
    echo -e "${RED}Missing required tools. Please run ./install-tools.sh first${NC}"
    exit 1
fi

echo -e "${GREEN}✓ All prerequisites are installed${NC}"
echo ""

echo -e "${YELLOW}[1/8] Setting up k3d cluster...${NC}"
if k3d cluster list | grep -q "iot-cluster"; then
    echo "Deleting existing cluster..."
    k3d cluster delete iot-cluster
fi

echo "Creating k3d cluster..."
k3d cluster create iot-cluster \
      -p "8888:8888@loadbalancer" \
      --wait

echo "Waiting for cluster to be ready..."
sleep 10

echo -e "${GREEN}✓ k3d cluster created successfully${NC}"

echo ""
echo -e "${YELLOW}[2/8] Installing ArgoCD...${NC}"
if kubectl get namespace argocd &> /dev/null; then
    echo "ArgoCD namespace already exists. Skipping installation..."
    echo -e "${GREEN}✓ ArgoCD already installed${NC}"
else
    kubectl create namespace argocd
    kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
    echo "Waiting for ArgoCD to be ready..."
    kubectl wait --for=condition=available --timeout=300s deployment/argocd-server -n argocd
    echo -e "${GREEN}✓ ArgoCD installed${NC}"
fi

echo ""
echo -e "${YELLOW}[3/8] Creating dev and gitlab namespaces...${NC}"
kubectl create namespace dev &> /dev/null || true
kubectl create namespace gitlab &> /dev/null || true
echo -e "${GREEN}✓ Namespaces created successfully${NC}"

echo ""
echo -e "${YELLOW}[4/8] Installing GitLab...${NC}"
if helm list -n gitlab 2>/dev/null | grep -q "gitlab"; then
   print_warning "GitLab already installed. Skipping..."
else
    print_info "Adding GitLab Helm repository..."
    helm repo add gitlab https://charts.gitlab.io/ 2>/dev/null || true
    helm repo update
    
    print_info "Installing GitLab (this will take several minutes)..."

    helm install gitlab gitlab/gitlab \
        --namespace gitlab \
        --set global.hosts.externalIP=$DROPLET_IP \
        --set certmanager-issuer.email=admin@example.com \
        --timeout 900s \
        -f ./confs/gitlab-values.yaml
    
    print_info "Waiting for GitLab to be ready (this may take 5-10 minutes)..."
    
    # Wait for GitLab pods
    for i in {1..60}; do
        if kubectl get pods -n gitlab 2>/dev/null | grep -q "Running"; then
            print_info "GitLab pods are starting..."
            break
        fi
        sleep 5
    done
    
    # Wait for webservice to be ready
    kubectl wait --for=condition=ready pod -l app=webservice -n gitlab --timeout=600s 2>/dev/null || print_warning "GitLab may still be starting up..."
fi

echo ""
echo -e "${YELLOW}[5/8] Starting port-forwards...${NC}"

# Kill any existing kubectl port-forwards
print_info "Cleaning up any existing kubectl port-forwards..."
pkill -f "kubectl port-forward.*gitlab" 2>/dev/null || true
pkill -f "kubectl port-forward.*argocd" 2>/dev/null || true
sleep 2

GITLAB_LOCAL_PORT=8181
ARGOCD_LOCAL_PORT=8443

print_info "Starting port-forward for GitLab on port $GITLAB_LOCAL_PORT..."
kubectl port-forward -n gitlab svc/gitlab-webservice-default $GITLAB_LOCAL_PORT:8181 --address 0.0.0.0 > /tmp/gitlab-portforward.log 2>&1 &
GITLAB_PORT_FORWARD_PID=$!
sleep 2

print_info "GitLab port-forward started (PID: $GITLAB_PORT_FORWARD_PID)"

print_info "Starting port-forward for ArgoCD on port $ARGOCD_LOCAL_PORT..."
kubectl port-forward svc/argocd-server -n argocd $ARGOCD_LOCAL_PORT:443  --address 0.0.0.0 > /tmp/argocd-portforward.log 2>&1 &
ARGOCD_PORT_FORWARD_PID=$!
sleep 2

print_info "ArgoCD port-forward started (PID: $ARGOCD_PORT_FORWARD_PID)"

sleep 1

echo ""
echo -e "${YELLOW}[6/8] Retrieving credentials...${NC}"
sleep 5

GITLAB_PASSWORD=$(kubectl get secret gitlab-gitlab-initial-root-password -n gitlab -o jsonpath='{.data.password}' 2>/dev/null | base64 --decode || echo "Password not ready yet")
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" 2>/dev/null | base64 -d || echo "Password not ready yet")

# # Get GitLab service details
GITLAB_SVC="gitlab-webservice-default"
GITLAB_INTERNAL_URL="http://${GITLAB_SVC}.gitlab.svc.cluster.local:8181"
GITLAB_EXTERNAL_URL="http://${DROPLET_IP}:${GITLAB_LOCAL_PORT}"

# Wait longer and check if GitLab is fully initialized
echo ""
echo -e "${YELLOW}[7/8] Ensuring GitLab is fully initialized...${NC}"
print_info "Waiting for GitLab database to be ready..."
for i in {1..20}; do
    if kubectl exec -n gitlab deploy/gitlab-toolbox -- gitlab-rake gitlab:env:info 2>/dev/null | grep -q "GitLab"; then
        print_info "GitLab environment is ready!"
        break
    fi
    echo -n "."
    sleep 10
done
echo ""

sleep 15

echo ""
echo -e "${YELLOW}[7.5/8] Configuring GitLab and ArgoCD integration...${NC}"
print_info "Creating GitLab Personal Access Token..."

GITLAB_TOKEN=$(kubectl exec -n gitlab deploy/gitlab-toolbox -- \
    gitlab-rails runner "
    begin
      user = User.find_by_username('root')
      
      # Check if token already exists
      existing_token = user.personal_access_tokens.active.find_by_name('argocd-token')
      if existing_token
        puts existing_token.token
      else
        token = user.personal_access_tokens.create(
          name: 'argocd-token',
          scopes: [:api, :read_repository, :write_repository],
          expires_at: 1.year.from_now
        )
        token.set_token('argocd-gitlab-token-$(date +%s)')
        token.save!
        puts token.token
      end
    rescue => e
      puts \"ERROR: #{e.message}\"
      exit 1
    end
" 2>&1 | grep -v "^$" | tail -1)


print_info "GitLab token created successfully!"

print_info "Creating GitLab project 'ylachhab'..."

PROJECT_RESPONSE=$(curl -k -s -X POST "http://localhost:${GITLAB_LOCAL_PORT}/api/v4/projects" \
    --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    --header "Content-Type: application/json" \
    --data '{
        "name": "ylachhab",
        "visibility": "public"
    }')


    print_info "Project created successfully (ID: $PROJECT_ID)"


print_info "Pushing ylachhab-iot repository to GitLab..."

# Use relative path from script location
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOT_REPO_DIR="${HOME}/ylachhab-iot"

cd "$IOT_REPO_DIR"

print_info "Configuring git for ylachhab-iot repository..."
git init 2>/dev/null || true
git config user.name "root" 2>/dev/null || true
git config user.email "admin@example.com" 2>/dev/null || true

# Check if remote already exists
if git remote | grep -q "gitlab"; then
    print_info "Updating existing gitlab remote..."
    git remote set-url gitlab "http://root:${GITLAB_TOKEN}@localhost:${GITLAB_LOCAL_PORT}/root/ylachhab.git"
else
    print_info "Adding gitlab remote..."
    git remote add gitlab "http://root:${GITLAB_TOKEN}@localhost:${GITLAB_LOCAL_PORT}/root/ylachhab.git"
fi

# Ensure we're on main branch
CURRENT_BRANCH=$(git branch --show-current)
if [ -z "$CURRENT_BRANCH" ] || [ "$CURRENT_BRANCH" != "main" ]; then
    print_info "Creating/switching to main branch..."
    git checkout -B main 2>/dev/null || git branch -M main 2>/dev/null || true
fi

# Commit any changes if needed
if [ -n "$(git status --porcelain)" ]; then
    print_info "Committing changes..."
    git add .
    git commit -m "Update deployment configuration" || true
fi

print_info "Pushing to GitLab..."
# Push to GitLab with error handling
if git push gitlab main --force 2>&1 | tee /tmp/git-push.log; then
    print_info "Successfully pushed ylachhab-iot to GitLab!"
else
    print_error "Failed to push to GitLab. Check /tmp/git-push.log for details"
    cat /tmp/git-push.log
    cd "$SCRIPT_DIR"
    exit 1
fi

# Return to script directory
cd "$SCRIPT_DIR"

print_info "ylachhab-iot repository pushed to GitLab successfully!"


# Apply ArgoCD application
echo ""
echo -e "${YELLOW}[8/8] Creating ArgoCD application...${NC}"
print_info "Applying ArgoCD application configuration..."
kubectl apply -f "${SCRIPT_DIR}/../confs/argocd.yaml"

print_info "Waiting for ArgoCD to sync the application..."
sleep 10


print_info "ArgoCD application created!"

echo ""
echo "================================================"
echo -e "${GREEN}Setup Complete!${NC}"
echo "================================================"
echo ""
echo "Port-Forwards (Running in Background):"
echo "  GitLab:  ${GITLAB_EXTERNAL_URL} (PID: $GITLAB_PORT_FORWARD_PID)"
echo "  ArgoCD:  https://$DROPLET_IP:${ARGOCD_LOCAL_PORT} (PID: $ARGOCD_PORT_FORWARD_PID)"
echo ""
echo "GitLab:"
echo "  URL: ${GITLAB_EXTERNAL_URL}"
echo "  Username: root"
echo "  Password: $GITLAB_PASSWORD"
echo ""
echo "ArgoCD:"
echo "  URL: https://$DROPLET_IP:${ARGOCD_LOCAL_PORT}"
echo "  Username: admin"
echo "  Password: $ARGOCD_PASSWORD"
echo ""
echo "Repository:"
echo "  Internal URL: ${GITLAB_INTERNAL_URL}/root/ylachhab.git"
echo "  External URL: ${GITLAB_EXTERNAL_URL}/root/ylachhab"
echo ""
echo "Application:"
echo "  Test: curl http://$DROPLET_IP:8888/"
echo ""

sleep 5

if curl -s http://localhost:8888/ 2>/dev/null | grep -q "v2"; then
    echo -e "${GREEN}✓ Application is responding correctly!${NC}"
    curl http://localhost:8888/
else
    echo -e "${YELLOW}⚠ Application might need more time. ArgoCD sync may be in progress...${NC}"
    echo -e "${YELLOW}  Check ArgoCD UI or run: kubectl get application -n argocd iot-app${NC}"
    echo -e "${YELLOW}  Try: curl http://$DROPLET_IP:8888/${NC}"
fi

echo ""
echo -e "${GREEN}Setup completed successfully!${NC}"