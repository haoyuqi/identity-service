<h1 align="center">Identity Service</h1>

<p align="center">
  <a href="https://github.com/haoyuqi/identity-service/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/haoyuqi/identity-service/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/haoyuqi/identity-service/actions/workflows/container-smoke.yml"><img alt="Container smoke test" src="https://github.com/haoyuqi/identity-service/actions/workflows/container-smoke.yml/badge.svg?branch=main"></a>
  <a href="https://laravel.com/docs/13.x"><img alt="Laravel 13" src="https://img.shields.io/badge/Laravel-13-FF2D20?logo=laravel&logoColor=white"></a>
  <a href="https://github.com/haoyuqi/identity-service/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/release/haoyuqi/identity-service.svg"></a>
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
</p>

<p align="center">
  English | <a href="README.zh-CN.md">简体中文</a>
</p>

Identity Service is a private administrator console built on Laravel 13. Accounts and audit records live in PostgreSQL 18; sessions live in Redis.

There is no public registration, self-service password reset or token API. Administrators are created from a trusted shell.

## Requirements

- PHP 8.4.27 or later, or 8.5.12 or later on PHP 8.5, with `pdo_pgsql` and `redis`
- Composer 2
- Node.js 24 and npm for the Vite asset build
- PostgreSQL 18
- Redis

## Getting started

```sh
composer install
npm ci
npm run build
cp .env.example .env
php artisan key:generate
php artisan migrate
```

Fill in the connections in `.env`, then serve the `public/` directory behind TLS. Sign-in starts at `/admin/login`.

## Configuration

`.env.example` holds working local values; production secrets belong in the platform secret store.

Vite builds `resources/css/auth.css` into `public/build/assets/auth-<hash>.css` and writes `public/build/manifest.json`; `@vite` reads that manifest, so changing the stylesheet changes its hashed URL while unchanged content keeps the same one. The build output is not committed.

| Variable | Purpose |
| --- | --- |
| `APP_KEY` | Encrypts session data. Keep it across deployments. |
| `ASSET_URL` | Optional trusted HTTPS asset prefix, e.g. `https://static.example.org/identity`. Expose the image's build output under `build/assets/` there (proxy or copy) before enabling; `build/manifest.json` stays in the app. Set at runtime, as a Docker build argument or as a public Actions variable for releases. Leave unset for same-origin assets. Use a DNS host and simple path without query or fragment. CSP permits only that build directory. |
| `ASSET_PRECONNECT` | Emit `dns-prefetch` and `preconnect` hints for only the valid origin parsed from `ASSET_URL`. Defaults to `true`; no hints appear without a valid asset URL. Set to `false` to disable both. Can be overridden at runtime. |
| `ASSET_BROTLI` | Docker build option for Apache negotiated Brotli compression of the built login stylesheet under `build/assets/`. Defaults to `true`; pass `--build-arg ASSET_BROTLI=false` to omit the module. Apache handles encoding negotiation and falls back to gzip or identity. |
| `APP_URL` | Public origin behind the reverse proxy. |
| `DB_*` | PostgreSQL 18 connection. |
| `SESSION_DRIVER`, `SESSION_CONNECTION` | Redis session storage. |
| `SESSION_LIFETIME` | Idle lifetime in minutes. |
| `SESSION_ENCRYPT`, `SESSION_SECURE_COOKIE` | Keep both `true` outside local HTTP development. |
| `REDIS_*` | Redis endpoint and credentials. |
| `CACHE_STORE`, `REDIS_CACHE_DB` | Redis cache on its own database. |
| `LOG_CHANNEL` | `stderr` in production. |

## Administrator commands

| Command | Purpose |
| --- | --- |
| `php artisan identity:admin:bootstrap` | Create the first administrator. |
| `php artisan identity:admin:reset-password` | Set a new password for an account. |

Both hide the password input and never accept it as an argument. Each change commits with its audit row in one transaction.

## Access rules

- Only enabled administrators reach `/admin`; others are sent to `/admin/login`.
- Login allows five attempts per minute per email and address, and twenty-five per address.
- Changing a password invalidates existing sessions.
- Administrators cannot disable themselves or the last enabled administrator.

## Testing

| Command | Purpose |
| --- | --- |
| `composer validate --strict` | Validate the Composer manifest. |
| `vendor/bin/pint --test` | Check formatting. |
| `vendor/bin/phpstan analyse --no-progress` | Run Larastan at level 5. |
| `composer test:coverage` | Run the suite and require 100% `app/` line coverage. |
| `composer audit --locked --no-interaction` | Audit locked dependencies. |
| `osv-scanner scan --lockfile composer.lock` | Scan locked dependencies with OSV-Scanner; CI adds it as a step after `composer audit` in the quality job. |

Build the frontend assets with `npm ci && npm run build` before running the suite; `@vite` reads `public/build/manifest.json`. Tests need a dedicated PostgreSQL 18 role and database:

```sql
CREATE ROLE identity_service_test LOGIN CREATEDB NOSUPERUSER;
```

Set `.env.testing` from `.env.example` with a fresh `APP_KEY`, `TEST_DB_HOST` and `TEST_DB_PASSWORD`. The guard requires port `5432` and the `identity_service_test` database and role. CI requires exactly 100% line coverage for `app/`.

## Deployment and operations

For the image, optional bundled or external PostgreSQL/Redis, Compose commands,
upgrades and rollback, see the [Docker deployment guide](docs/docker-deployment.md).

Copy `compose.env.example` to the ignored `.env`; Compose interpolates it and the
app loads it through `env_file` (`COMPOSE_ENV_FILE` selects another path, and the
entry is optional so CI can pass exported variables instead). `COMPOSE_PROFILES`
chooses the dependencies: empty uses external PostgreSQL and Redis, while
`database,redis` bundles both and equals `--profile database --profile redis`.
For external services, set `POSTGRES_NETWORK_EXTERNAL`, `REDIS_NETWORK_EXTERNAL`
and `INGRESS_NETWORK_EXTERNAL` with the corresponding `*_NETWORK` names so the
app joins host-owned networks; on `ingress` it answers to `identity-upstream`
for the reverse proxy.

- Run as a non-root user on port 8080 behind TLS, and set `TRUSTED_PROXIES` to the exact reverse-proxy CIDR; never use `*`.
- Keep sessions and cache on separate Redis databases; `cache:clear` flushes its database and would sign everyone out.
- Back up with `pg_dump`, keep `APP_KEY` outside the backup, and rotate it after a restore.
- Use `/up` to decide restarts and `/ready` to decide traffic.
- Publish by pushing a `vX.Y.Z` tag on `main`. The workflow runs CI, both architecture container smoke checks, publishes the GHCR image, then creates the release; a manual dispatch only previews the notes.

## License

Project code is licensed under the [MIT license](LICENSE).
