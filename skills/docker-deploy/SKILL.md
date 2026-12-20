---
name: docker-deploy
description: Write or fix Dockerfiles, docker-compose files and deploy steps. Use when asked to dockerize an app, shrink an image, fix a container that fails to build or start, set up compose, or deploy via CI or a server. Not for env vars alone (env-config) or CI test failures (fix-ci).
---

# Docker and Deploy

The app builds into a small, reproducible, non-root image, runs via compose or the target platform, and the deploy path is documented and verified.

## Inputs to collect
1. Detect the stack and run command: read `package.json` scripts, `composer.json`, `pyproject.toml`/`requirements.txt`, `go.mod`, `Cargo.toml`; note the runtime version (`.nvmrc`, `engines`, `python_requires`, `go` directive).
2. Existing files: `ls Dockerfile* docker-compose*.yml compose*.y*ml .dockerignore .github/workflows 2>/dev/null`; read each.
3. Read the config sources (`.env.example`, config module) to list required env vars, ports and volumes.
4. Check tooling: `docker --version && docker compose version`.
5. Ask the user only if the deploy target (VPS over SSH, registry + orchestrator, PaaS) is unknown and a deploy step is requested.

## Procedure
0. If a Dockerfile or compose file exists, run `scripts/dockerfile-lint.sh .` first and fix every FAIL; it needs no docker daemon. Run it again at the end.
1. Create or fix `.dockerignore` first (template: `assets/dockerignore.template`): `.git`, `node_modules`, `vendor`, `.env*` (keep `.env.example`), build output, logs, local caches.
2. For per-stack Dockerfiles (Node, PHP, Python, Go, Rust, .NET), size tips and a troubleshooting table read `references/dockerfile-patterns.md`; the Node starting point is `assets/Dockerfile.node.template`. Write a multi-stage Dockerfile: a build stage with dev dependencies, a final stage with only runtime artifacts. Use a pinned slim or alpine base tag matching the detected runtime version, never `latest`.
3. Order layers for cache: copy lockfile and manifest, install dependencies, then copy source. Use the lockfile-strict install (`npm ci`, `pnpm install --frozen-lockfile`, `composer install --no-dev --optimize-autoloader`, `pip install --no-cache-dir -r`).
4. Run as a non-root user (`USER`), set `WORKDIR`, `EXPOSE` the port, and use exec-form `CMD ["..."]`.
5. Add a `HEALTHCHECK` that hits the app health endpoint or a cheap command.
6. Pass config at runtime through env vars or `env_file`; never `COPY` a real `.env` or put secrets in `ARG`/`ENV`.
7. For a compose template, CI build/push workflow, SSH or platform deploy commands, rollback and the pre-deploy checklist read `references/compose-and-deploy.md`. Write `docker-compose.yml` when multiple services exist: named services, `depends_on` with `condition: service_healthy`, named volumes for data, explicit ports, `restart: unless-stopped`, a healthcheck per service.
8. Keep dev and prod separate: `docker-compose.override.yml` or a profile for bind mounts and hot reload; prod uses the built image only.
9. Fix build or start failures from the log: `docker build --progress=plain .` and `docker compose logs --tail=100 <service>`. Common causes: missing build dependency, wrong working directory, port bound to `127.0.0.1` inside the container (bind `0.0.0.0`), missing env var, file permission on volume.
10. CI/deploy: build, tag with the git sha (plus a semver tag on release), push to the registry, then deploy by pulling that exact tag. If SSH/server deploy → pull, `docker compose up -d`, wait for health, keep the previous tag for rollback.
11. Document the deploy and rollback commands in the existing README or deploy doc; do not create new docs unless asked.

## Verification
- `docker build -t <name>:test .` succeeds; `docker images <name>:test` shows the size.
- `docker run --rm -p <port>:<port> --env-file .env.example <name>:test` starts and the health endpoint responds (use `curl -fsS localhost:<port>/health`).
- `docker compose config -q` validates; `docker compose up -d` then `docker compose ps` shows all services healthy.
- `docker run --rm <name>:test id -u` prints a non-zero uid.
- A second build after a source-only change reuses the dependency layers.

## Output
```
Image: <base>, <size>, user <non-root>
Files: <Dockerfile, compose, .dockerignore, CI changes>
Run: <command>   Ports: <list>   Env required: <keys>
Deploy: <steps>   Rollback: <steps>
Verified: <commands and results>
Not verified: <e.g. remote deploy not executed>
```

## Rules
- NEVER bake secrets, keys or `.env` files into an image, build arg or compose file in git.
- NEVER use `latest` tags for base images or deploys.
- NEVER run `docker system prune`, `docker volume rm`, force pushes or remote deploys without user confirmation.
- NEVER expose database or admin ports publicly; bind to `127.0.0.1` or an internal network.
- Run containers as non-root.
- Report a deploy as done only after the health check passes on the target.

## Common mistakes
- Copying all source before installing dependencies → copy manifests first to keep the cache.
- Dev dependencies in the final image → use a multi-stage build.
- `depends_on` without health condition → the app starts before the DB is ready; add healthchecks.
- App listens on `localhost` in the container → bind `0.0.0.0`.
- Shell-form `CMD` swallowing signals → use exec form so the process receives SIGTERM.
- Data written to the container filesystem → mount a named volume.
