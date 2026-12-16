# Inception-of-Things

> A 42 school project: an introduction to Kubernetes from a developer's perspective. Set up small clusters with K3s and K3d, and discover the mechanics of continuous deployment with Argo CD.

## Table of Contents

- [About](#about)
- [Prerequisites](#prerequisites)
- [Project Structure](#project-structure)
- [Part 1: K3s and Vagrant](#part-1-k3s-and-vagrant)
- [Part 2: K3s and Three Simple Applications](#part-2-k3s-and-three-simple-applications)
- [Part 3: K3d and Argo CD](#part-3-k3d-and-argo-cd)
- [Bonus: GitLab](#bonus-gitlab)
- [Useful Commands](#useful-commands)
- [Resources](#resources)
- [Author](#author)

## About

This project walks through the basics of Kubernetes and continuous deployment:

| Part | Topic | Tools |
|------|-------|-------|
| 1 | A two-node K3s cluster (server + worker) on virtual machines | Vagrant, K3s |
| 2 | Three web applications routed by hostname through Ingress | K3s, Ingress |
| 3 | A K3d cluster with automatic deployment from a Git repository | K3d, Docker, Argo CD |
| Bonus | A local GitLab instance integrated into the cluster | GitLab, Helm |

## Prerequisites

- A Linux virtual machine or host
- [VirtualBox](https://www.virtualbox.org/)
- [Vagrant](https://www.vagrantup.com/)
- [Docker](https://www.docker.com/)
- [K3d](https://k3d.io/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)

## Project Structure

```
.
├── p1/        # K3s cluster with Vagrant (Server + ServerWorker)
├── p2/        # K3s with three apps and Ingress
├── p3/        # K3d cluster and Argo CD
└── bonus/     # GitLab integration (optional)
```

> Adjust the folder names above to match your repository.

## Part 1: K3s and Vagrant

Creates two virtual machines with Vagrant, each with a dedicated IP on the `eth1` interface:

| Machine | Role | IP |
|---------|------|----|
| `<login>S` | Server (controller) | `192.168.56.110` |
| `<login>SW` | ServerWorker (agent) | `192.168.56.111` |

### Usage

```bash
cd p1
vagrant up
vagrant ssh <login>S
kubectl get nodes -o wide
```

Both nodes should appear with the status `Ready`.

To stop or remove the machines:

```bash
vagrant halt      # stop
vagrant destroy   # delete
```

## Part 2: K3s and Three Simple Applications

Runs a single K3s server VM hosting three web applications, reachable through Ingress based on the `Host` header.

| Host | Application |
|------|-------------|
| `app1.com` | app1 |
| `app2.com` | app2 (3 replicas) |
| any other host | app3 (default) |

### Usage

```bash
cd p2
vagrant up
```

Test from your host machine:

```bash
curl -H "Host: app1.com" 192.168.56.110
curl -H "Host: app2.com" 192.168.56.110
curl 192.168.56.110
```

## Part 3: K3d and Argo CD

Sets up a K3d cluster (K3s inside Docker) with Argo CD, which automatically deploys an application from a public GitHub repository.

Two namespaces are used:

- `argocd`: contains Argo CD
- `dev`: contains the application deployed by Argo CD

### Usage

```bash
cd p3
./scripts/install.sh   # installs the required tools and creates the cluster
```

Check that everything is running:

```bash
kubectl get ns
kubectl get pods -n argocd
kubectl get pods -n dev
```

Access the Argo CD UI:

```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
```

Then open `https://localhost:8080`.

Get the initial admin password:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d
```

### Testing continuous deployment

The application has two versions (`v1` and `v2`). To test:

1. Change the image tag in the Git repository's manifest from `v1` to `v2`.
2. Push the change.
3. Argo CD detects it and updates the application in the `dev` namespace.
4. Verify:

```bash
curl http://localhost:8888
```

## Bonus: GitLab

*(Optional)* Deploys a local GitLab instance in its own `gitlab` namespace and uses it as the source repository for Argo CD.

```bash
cd bonus
# add your setup instructions here
```

## Useful Commands

```bash
kubectl get all -A                         # list everything in the cluster
kubectl describe pod <pod-name> -n <ns>    # inspect a pod
kubectl logs <pod-name> -n <ns>            # view logs
k3d cluster list                           # list K3d clusters
k3d cluster delete <name>                  # delete a K3d cluster
```

## Resources

- [K3s documentation](https://docs.k3s.io/)
- [K3d documentation](https://k3d.io/)
- [Vagrant documentation](https://developer.hashicorp.com/vagrant/docs)
- [Argo CD documentation](https://argo-cd.readthedocs.io/)
- [Kubernetes documentation](https://kubernetes.io/docs/home/)

## Author

**naimaelbaz**: [GitHub](https://github.com/naimaelbaz)
