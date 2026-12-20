# Dockerfile patterns per stack

Open this file at Procedure steps 2-5 of SKILL.md. Pick the stack, adapt versions and paths from the detected project files. Template for Node: `assets/Dockerfile.node.template`; ignore file: `assets/dockerignore.template`.

Shared rules: pinned tag matching the runtime version; manifests copied before source; strict lockfile install; final stage has only runtime artifacts; `USER` non-root; exec-form `CMD`; app binds `0.0.0.0`.

## Node (npm / pnpm / yarn)
| Manager | Install line |
|---|---|
| npm | `npm ci` |
| pnpm | `corepack enable && pnpm install --frozen-lockfile` |
| yarn | `corepack enable && yarn install --immutable` |
Copy `package.json` plus the lockfile (and `.npmrc`, workspace files) before `COPY . .`. Static frontends (Vite, Next export): build stage as above, final stage `nginx:<tag>-alpine` with `COPY --from=build /app/dist /usr/share/nginx/html` and `USER nginx` requires a config listening on a port above 1024.
Next.js standalone: set `output: "standalone"`, copy `.next/standalone`, `.next/static`, `public`; `CMD ["node","server.js"]`; `ENV HOSTNAME=0.0.0.0`.

## PHP (Laravel / Symfony)
```dockerfile
FROM composer:2 AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --prefer-dist --no-interaction
COPY . .
RUN composer dump-autoload --optimize

FROM php:8.3-fpm-alpine
WORKDIR /var/www/html
COPY --from=vendor --chown=www-data:www-data /app ./
USER www-data
```
Add required extensions with `docker-php-ext-install` in the final stage (pdo_mysql, intl, opcache). Pair with an nginx service in compose that proxies to `php-fpm:9000`. Writable dirs (`storage`, `bootstrap/cache`) belong to `www-data`; persist `storage` as a named volume.

## Python
```dockerfile
FROM python:3.12-slim AS build
WORKDIR /app
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 PATH="/opt/venv/bin:$PATH"
WORKDIR /app
COPY --from=build /opt/venv /opt/venv
COPY . .
RUN useradd -r -u 10001 app && chown -R app /app
USER app
CMD ["gunicorn", "-b", "0.0.0.0:8000", "app.wsgi:application"]
```
poetry: export with `poetry export -f requirements.txt --without-hashes` in the build stage, or `poetry install --only main --no-root`. uv: `uv sync --frozen --no-dev`.

## Go
```dockerfile
FROM golang:1.22-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/app ./cmd/app

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /out/app /app
USER nonroot:nonroot
ENTRYPOINT ["/app"]
```
Distroless has no shell or curl; use an app-native health subcommand or let the orchestrator probe over HTTP.

## Rust
Build stage `rust:<ver>-slim` with `cargo build --release` (cache deps via `cargo fetch` after copying `Cargo.toml` and `Cargo.lock`); final stage `debian:bookworm-slim` or distroless `cc`, copy the binary, non-root user.

## .NET
`mcr.microsoft.com/dotnet/sdk:<ver>` for `dotnet publish -c Release -o /out --no-restore` after `COPY *.csproj` and `dotnet restore`; final `mcr.microsoft.com/dotnet/aspnet:<ver>`, `USER app`, `ENV ASPNETCORE_URLS=http://+:8080`.

## Size and speed checklist
- Alpine vs slim: alpine uses musl; if native modules fail (node-gyp, Python wheels), switch to `-slim`.
- One `RUN` per logical step, clean caches in the same layer (`rm -rf /var/lib/apt/lists/*`, `--no-install-recommends`).
- BuildKit cache mounts: `RUN --mount=type=cache,target=/root/.npm npm ci`.
- `docker history <image>` and `docker image ls` to find heavy layers.
- Do not `chmod -R` or `chown -R` on large dirs in a separate layer; use `COPY --chown`.

## Troubleshooting table
| Symptom | Likely cause | Fix |
|---|---|---|
| Container exits immediately | wrong CMD path or missing env | `docker logs`, run with `sh` entrypoint override |
| Connection refused from host | app bound to 127.0.0.1 | bind `0.0.0.0` |
| `EACCES` / permission denied | volume owned by root | `chown` in image or compose `user:` match |
| Build cache never hits | `COPY .` before install | copy manifests first |
| Signal ignored, slow stop | shell-form CMD or wrapper script | exec form, `exec "$@"` in entrypoint |
| Works locally, not in image | file in `.dockerignore` or case sensitivity | check ignore file, path casing |
