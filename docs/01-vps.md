# Stage 1: AWS EC2 with Docker Compose

## Architecture

```mermaid
flowchart LR
    user([User]) -->|HTTPS 443| nginx
    subgraph ec2["EC2 m7i-flex.large, eu-north-1"]
        nginx --> frontend["frontend (SSR)"]
        nginx -->|/api, /docs, /health| backend["backend (FastAPI)"]
        backend --> db[("PostgreSQL + pgvector")]
        backend --> files[("uploads volume")]
        prometheus --> backend
        grafana --> prometheus
        prometheus --> alertmanager
    end
    backend --> llm["Cohere / Gemini APIs"]
```

Placeholders used below: `<ELASTIC_IP>`.

## 1. Server, network and DNS

**Goal:** a server with a stable public address behind the domain.

| Setting | Value |
|---|---|
| OS | Ubuntu Server 24.04 LTS |
| Type | m7i-flex.large (2 vCPU, 8 GB) |
| Disk | 30 GB gp3 |
| Inbound | 22 from my IP, 80 and 443 from anywhere |

An Elastic IP is associated with the instance. At Namecheap, `A` records for `@` and `www` point to it.

**Result:** `nslookup cairnsource.space` returns the Elastic IP.

![EC2 instance](screenshots/01-ec2.png)
![Security group](screenshots/02-security-group.png)
![DNS records](screenshots/03-dns.png)

**Why:** the embedding model runs inside the backend next to the database and monitoring, so small instances are not enough.

## 2. Docker and the deploy user

**Goal:** install Docker from its official apt repository and separate deployment from administration.

```bash
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo adduser github_user
sudo usermod -aG docker github_user
sudo mkdir -p /opt/cairn && sudo chown github_user:github_user /opt/cairn
```

The repository setup follows the [Docker documentation](https://docs.docker.com/engine/install/ubuntu/).

**Result:** `github_user` runs Docker and has its own SSH key, without `sudo`.

![Docker versions and running containers](screenshots/04-docker.png)

**Why:** a dedicated key can be revoked on its own. Note that the `docker` group is effectively root access, so the key is treated as highly sensitive.

## 3. Application

**Goal:** run a tagged release with secrets that exist only on the server.

```bash
git clone --branch v1.0.0 https://github.com/mohamedibraham/Cairn.git /opt/cairn
cd /opt/cairn
cp infrastructure/.env.example infrastructure/.env
cp Backend/app/.env.example Backend/app/.env
chmod 600 infrastructure/.env Backend/app/.env
# fill in: database password, JWT secret, Grafana password, API keys,
# ENV=production, CORS_ALLOWED_ORIGINS, LLM_REQUESTS_PER_MINUTE
# SMTP password goes to infrastructure/secrets/smtp_password.txt
cd infrastructure
docker compose --profile monitoring up -d --build
```

**Result:** `/health/ready` returns `200`.

![Containers](screenshots/05-containers.png)

**Why:** deploying a tag makes the running version known and repeatable.

## 4. HTTPS

**Goal:** encrypt all traffic and renew certificates without manual work.

```bash
docker stop cairn_nginx
sudo certbot certonly --standalone -d cairnsource.space -d www.cairnsource.space

# as github_user, from /opt/cairn/infrastructure
docker compose -f docker-compose.yaml -f /opt/cairn-deploy/vps/docker-compose.prod.yaml \
  --profile monitoring up -d

sudo certbot reconfigure --cert-name cairnsource.space --webroot -w /var/www/certbot \
  --deploy-hook "docker exec cairn_nginx nginx -s reload"
sudo certbot renew --dry-run
```

Both `-f` files must be passed on every `up`, otherwise nginx returns to plain HTTP.

**Result:**

| Check | Response |
|---|---|
| `http://cairnsource.space` | 301 to HTTPS |
| `https://cairnsource.space/health/ready` | 200 |
| `https://cairnsource.space/metrics` | 404 |
| `certbot renew --dry-run` | success |

![HTTPS](screenshots/06-https.png)

**Why:** nginx also limits login and register requests to 10 per minute per address.

## 5. Monitoring

**Goal:** see the system without exposing dashboards.

```bash
ssh -i <key> -L 3001:localhost:3000 ubuntu@<ELASTIC_IP>   # then open http://localhost:3001
```

![Infrastructure dashboard](screenshots/07-grafana.png)
![FastAPI dashboard](screenshots/07-grafana-fastapi.png)
![LLM dashboard](screenshots/07b-grafana-llm.png)

**Why:** Grafana, Prometheus and Alertmanager listen on `127.0.0.1` only.

## 6. Backup and restore

**Goal:** be able to recover the database and uploaded files.

```bash
/opt/cairn-deploy/vps/backup.sh
/opt/cairn-deploy/vps/restore-test.sh
# daily at 02:00 UTC (crontab of github_user)
0 2 * * * /opt/cairn-deploy/vps/backup.sh >> /opt/cairn-deploy/backups/backup.log 2>&1
```

**Result:** the first restore test recovered 21 tables, and the files archive held 2 files.

![Restore test](screenshots/08-restore.png)

**Why:** a backup is trusted only after it has been restored. Backups on the same disk are copied off the server with `scp`.

## Cost

| Item | Billing |
|---|---|
| EC2 instance | per hour while running |
| 30 GB gp3 volume | monthly, also while stopped |
| Public IPv4 (Elastic IP) | per hour, also while stopped |

Paid from AWS free plan credits.

## Problems found and fixed

| Problem | Cause | Fix |
|---|---|---|
| Fresh clone could not build the backend | `alembic.ini` was ignored by Git | Versioned it without credentials; the URL comes from settings |
| `npm ci` failed | lock file out of sync | Regenerated `package-lock.json` |
| Migrations crashed | `PostgresDsn` used as a string | Converted with `str()` |
| nginx restart loop | duplicated `proxy_http_version` | Rewrote the server block |
| Upload returned 404 | no project existed, empty id in the URL | The UI asks to create a project first |

## Known limitations and next steps
- A single server is a single point of failure.
- Images are built on the server.
- Off-server backups are manual; sending them to S3 is planned.
- Deployment is manual; GitHub Actions is the next step.
