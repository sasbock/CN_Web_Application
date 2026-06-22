# Cloud Notes — Cloud-Native Kubernetes Web Application

A notes application deployed on Kubernetes with user authentication, PostgreSQL persistence, an nginx reverse proxy, and an NGINX Ingress Controller.

## Architecture

```
                    ┌─────────────────────────┐
  Client ──────────►│  NGINX Ingress Controller│  (NodePort)
                    └───────────┬─────────────┘
                                │
                    ┌───────────▼─────────────┐
                    │   nginx Reverse Proxy   │  (2 replicas)
                    │  static UI + /api proxy │
                    └───────────┬─────────────┘
                                │
              ┌─────────────────┼─────────────────┐
              │                 │                 │
    ┌─────────▼────────┐ ┌──────▼──────┐ ┌───────▼───────┐
    │  FastAPI Backend │ │  FastAPI    │ │  PostgreSQL   │
    │   (replica 1)    │ │ (replica 2) │ │   (PVC)       │
    └──────────────────┘ └─────────────┘ └───────────────┘
```

## Components

| Component | Purpose |
|-----------|---------|
| **Ingress Controller** | External HTTP entry point into the cluster |
| **nginx reverse proxy** | Serves the web UI and proxies `/api/*` to the backend |
| **FastAPI backend** | JWT authentication and notes CRUD API |
| **PostgreSQL** | Persistent database for users and notes |

## Prerequisites

- Kubernetes cluster (tested on v1.36 with 1 master + 2 workers)
- `kubectl` configured with cluster admin access

## Deploy

```bash
chmod +x scripts/deploy.sh
./scripts/deploy.sh
```

The script creates ConfigMaps from the application source, deploys all workloads, installs the NGINX Ingress Controller, and prints the access URL.

## Usage

1. Open the URL printed by the deploy script (e.g. `http://192.168.0.202:30080` on a worker node)
2. **Register** a new account
3. **Log in** and create notes
4. Notes are stored in PostgreSQL and scoped per user

Use a **worker node IP**, not the control-plane IP, for NodePort access.

## API Endpoints

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/api/register` | No | Create account |
| POST | `/api/login` | No | Get JWT token |
| GET | `/api/notes` | Bearer | List your notes |
| POST | `/api/notes` | Bearer | Create a note |
| DELETE | `/api/notes/{id}` | Bearer | Delete a note |

## Project Layout

```
app/           FastAPI backend source + Dockerfile
nginx/         Reverse proxy config, frontend, Dockerfile
k8s/           Kubernetes manifests
scripts/       deploy.sh
```

## Teardown

```bash
./scripts/teardown.sh
```

## Ingress note

If applying the Ingress resource fails with an admission webhook timeout, the API server cannot reach the ingress-nginx validation webhook. The app remains available via the nginx NodePort (`30080`). After fixing control-plane-to-pod networking, run:

```bash
kubectl apply -f k8s/ingress/ingress.yaml
```

## Building Container Images (optional)

Dockerfiles are provided under `app/` and `nginx/` for building custom images when a container runtime is available:

```bash
docker build -t notes-backend:latest ./app
docker build -t notes-nginx:latest ./nginx
```
