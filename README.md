# Cairn Deployment

Deployment of [Cairn](https://github.com/mohamedibraham/Cairn), a team RAG application (FastAPI, TanStack Start, PostgreSQL with pgvector).
The application repository shows how it is built. This repository shows how it is deployed and operated.

**Live:** https://cairnsource.space

![Cairn answering with cited sources](docs/screenshots/09-app.png)

| Stage | Target | Status |
|---|---|---|
| 1 | [Single VPS on AWS EC2 with Docker Compose](docs/01-vps.md) | Deployed |
| 2 | Google Cloud (Cloud Run, Cloud SQL, Cloud Storage) | Planned |
| 3 | Kubernetes | Planned |

## Stage 1 highlights
- One origin for the web app and the API behind nginx, with HTTPS and automatic renewal.
- Web traffic uses ports 80 and 443. SSH accepts keys only, and dashboards are reached through an SSH tunnel.
- One-click deployment of a release with GitHub Actions, using a key that can only deploy.
- Prometheus, Grafana and Alertmanager run next to the application.
- Daily backup script, with a restore test into a temporary database.

## Layout
```text
docs/        step-by-step documentation and screenshots
vps/         production nginx config, Compose override, deploy, backup and restore scripts
.github/     deployment workflow
```
