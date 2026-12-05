# Task API — End-to-End DevOps Pipeline

A small REST API wrapped in a complete, production-style deployment pipeline:
containerization, CI/CD, Kubernetes, Infrastructure as Code, and monitoring.
The application is kept deliberately simple — the pipeline around it is the
point of this project.

## The real-world problem this addresses

Most teams don't fail because the application code is hard — they fail
because **getting code safely into production is manual, inconsistent, and
has no visibility**. This repo is a reference pipeline that solves that:

- **Consistent builds** — a multi-stage Dockerfile means "works on my machine"
  isn't a question; the same image runs locally, in CI, and in production.
- **Automated quality gates** — every push is linted and tested in CI before
  an image is ever built, so broken code can't reach a registry.
- **Reproducible infrastructure** — the AWS infrastructure (network, container
  registry, ECS cluster/service) is defined in Terraform, not clicked together
  by hand, so it can be recreated, reviewed, and version-controlled.
- **Safe rollout** — Kubernetes liveness/readiness probes and a
  HorizontalPodAutoscaler mean unhealthy pods are automatically removed from
  rotation and load is handled without manual intervention.
- **Observability from day one** — the app exposes a `/metrics` endpoint,
  scraped by Prometheus, visualized in Grafana, with alert rules for the two
  failures that matter most: the service being down, and an error spike.

## What's in the repo

```
app/                    Flask "Task API" — the application being deployed
tests/                  pytest suite (15 tests, run in CI)
Dockerfile              Multi-stage build, non-root user, container healthcheck
docker-compose.yml      App + Prometheus + Grafana, for local end-to-end testing
monitoring/             Prometheus scrape config + alert rules, Grafana dashboard
k8s/                    Deployment, Service, HPA, Ingress, ConfigMap
terraform/              AWS IaC: VPC, ECR, ECS Fargate cluster/service
.github/workflows/      CI/CD: lint -> test -> build & push image -> deploy
scripts/                deploy.sh (local one-command stack), smoke-test.sh
```

## Running it locally

```bash
./scripts/deploy.sh
```

This builds the image and starts the app, Prometheus, and Grafana together,
then runs a smoke test against `/health` and `/ready`.

- Task API: http://localhost:8080
- Prometheus: http://localhost:9090
- Grafana: http://localhost:3000 (login `admin` / `admin`) — the Task API
  dashboard is provisioned automatically.

### API

| Method | Path          | Description                          |
|--------|---------------|---------------------------------------|
| GET    | `/health`     | Liveness — is the process up?         |
| GET    | `/ready`      | Readiness — can it take traffic?      |
| GET    | `/metrics`    | Prometheus-format metrics             |
| GET    | `/version`    | App version                           |
| POST   | `/tasks`      | Create a task (`{"title": "..."}`)    |
| GET    | `/tasks`      | List tasks (optional `?done=true`)    |
| GET    | `/tasks/{id}` | Get one task                          |
| PUT    | `/tasks/{id}` | Update a task                         |
| DELETE | `/tasks/{id}` | Delete a task                         |

## Running tests

```bash
pip install -r app/requirements.txt pytest
pytest tests/ -v
```

All 15 tests pass locally and in CI.

## Deploying to Kubernetes

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/
```

The Deployment references `task-api:latest` — point it at your pushed image
(e.g. `ghcr.io/<you>/task-api:latest`) before applying in a real cluster.

## Provisioning the AWS infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

This creates a VPC, an ECR repository (with vulnerability scanning on push),
and an ECS Fargate cluster/service running the container. Push an image to the
ECR repo the output gives you, then update the ECS service to roll it out.

## CI/CD pipeline

On every push to `main` (`.github/workflows/ci-cd.yml`):

1. **Lint & test** — flake8 + the full pytest suite
2. **Build & push** — multi-stage Docker build, pushed to GitHub Container
   Registry, tagged with both the commit SHA and `latest`
3. **Deploy** — rolls the new image out (the kubectl step is left as a clearly
   labeled placeholder, since this public repo has no real cluster credentials
   — wiring in a `KUBE_CONFIG` secret makes it live)

## Why these specific choices

- **Liveness vs. readiness as separate endpoints** — conflating them means a
  pod that's just temporarily busy gets killed and restarted instead of
  simply being paused from traffic. Keeping them separate is a deliberate,
  commonly-missed design decision.
- **Hand-rolled Prometheus metrics, zero runtime dependencies** — shows the
  exposition format is understood, not just a library call.
- **Non-root container user** — a basic but frequently skipped hardening step.
- **`IMMUTABLE` ECR tags + scan-on-push** — a tag can't be silently
  overwritten, and known CVEs are caught before deployment, not after.

## What to say about it in an interview

> "It's a reference pipeline more than a product — the app is intentionally
> simple so the DevOps tooling around it is the focus. It covers the full
> path from a git push to a running, monitored service: CI runs tests and
> lint, builds a hardened Docker image, and pushes it to a registry; the
> infrastructure to run it is defined in Terraform rather than built by hand;
> and Kubernetes handles health checks and autoscaling, with Prometheus and
> Grafana giving visibility into whether it's actually healthy in production,
> not just 'deployed'."
