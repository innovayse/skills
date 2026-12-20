# Compose, CI build and deploy, rollback

Open this file at Procedure steps 7, 8, 10, 11 of SKILL.md.

## Compose template (app + database)
```yaml
services:
  app:
    image: ghcr.io/<owner>/<app>:${APP_TAG:-dev}
    build: .
    env_file: [.env]
    ports: ["127.0.0.1:3000:3000"]
    depends_on:
      db: { condition: service_healthy }
    healthcheck:
      test: ["CMD", "wget", "-qO-", "http://127.0.0.1:3000/health"]
      interval: 30s
      timeout: 3s
      retries: 3
      start_period: 10s
    restart: unless-stopped
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/db_password
    volumes: [dbdata:/var/lib/postgresql/data]
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 10s
      retries: 5
    restart: unless-stopped
volumes:
  dbdata:
```
Rules: database ports are not published (or bound to `127.0.0.1`); data lives in named volumes; secrets via `env_file` or Docker secrets, not literals; one reverse proxy (nginx, Caddy, Traefik) publishes 80/443.

Dev override: `docker-compose.override.yml` adds bind mounts and a dev command; production runs `docker compose -f docker-compose.yml up -d` so the override is ignored.

## Validate before running
```
docker compose config -q        # syntax and interpolation
docker compose build            # builds images
docker compose up -d && docker compose ps
docker compose logs --tail=100 <service>
```

## CI: build, tag, push (GitHub Actions)
```yaml
- uses: docker/setup-buildx-action@v3
- uses: docker/login-action@v3
  with: { registry: ghcr.io, username: "${{ github.actor }}", password: "${{ secrets.GITHUB_TOKEN }}" }
- uses: docker/build-push-action@v6
  with:
    push: true
    tags: |
      ghcr.io/${{ github.repository }}:${{ github.sha }}
    cache-from: type=gha
    cache-to: type=gha,mode=max
```
Add a semver tag only on release events. Deploy by exact sha or version tag, never a moving tag.

## Server deploy over SSH (needs user confirmation before running)
```
ssh <host> 'cd /srv/app && \
  PREV=$(cat .current_tag 2>/dev/null || echo none) && \
  echo "$PREV" > .previous_tag && \
  APP_TAG=<new-tag> docker compose pull app && \
  APP_TAG=<new-tag> docker compose up -d app && \
  echo <new-tag> > .current_tag'
```
Then poll health until it passes or a timeout (for example 60 s):
```
for i in $(seq 1 30); do curl -fsS https://<host>/health && exit 0; sleep 2; done; exit 1
```
If the poll fails, run rollback and report failure.

## Rollback
```
ssh <host> 'cd /srv/app && APP_TAG=$(cat .previous_tag) docker compose up -d app'
```
Database migrations: deploy backward-compatible migrations first (add columns before code uses them), remove old columns in a later release; otherwise rollback of the image does not undo schema changes. State this in the deploy notes.

## Registry and platform variants
| Target | Deploy action |
|---|---|
| VPS + compose | SSH recipe above |
| Kubernetes | `kubectl set image deploy/<name> app=<image>:<sha>` then `kubectl rollout status`; rollback `kubectl rollout undo` |
| Fly.io | `fly deploy --image <image>:<sha>`; rollback `fly releases` + `fly deploy --image <old>` |
| Cloud Run | `gcloud run deploy <svc> --image <image>:<sha>`; rollback by routing traffic to the previous revision |

## Pre-deploy checklist
- Image built from the commit being deployed; tag equals the sha.
- Required env vars present on the target (compare against `.env.example`).
- Backup of data volumes or database taken when the release includes migrations.
- Health endpoint defined and reachable from the probe.
- User confirmed the target and the command list.
