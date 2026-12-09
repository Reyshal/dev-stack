# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A local development infrastructure stack defined entirely in `docker-compose.yml` — there is no application code, build, lint, or test suite. Work here means editing the compose file and keeping `README.md` in sync with it.

Each data service is paired with a browser-based viewer, all on the shared `dev-stack-network` bridge network:

| Service | Host port | Viewer | Viewer port |
|---|---|---|---|
| MySQL 8.0 | 3306 | phpMyAdmin | 7901 |
| PostgreSQL 18 | 5432 | pgweb | 7909 |
| Elasticsearch 9.5.7 | 9200 / 9300 | Elasticvue, Kibana | 7903, 7905 |
| Memcached 1.6 | 11211 | phpCacheAdmin | 7902 |
| Redis 7 | 6379 | RedisInsight | 7904 |
| APM Server 9.5.7 | 8200 | Kibana (APM app) | 7905 |

Data services keep their standard ports; every web UI lives in the 79xx block (fallbacks in the README use 791x).

## Commands

```bash
docker compose config -q                  # validate the compose file after editing
docker compose up -d                      # start data services + viewers
docker compose --profile apm up -d        # also start Kibana + APM Server (opt-in, `apm` profile)
docker compose up -d <service> [<viewer>] # (re)create only what changed
docker compose --profile '*' config -q    # validate including profiled services
docker compose ps
docker compose logs -f <service>
curl http://localhost:9200/_cluster/health
```

## Things that span multiple files / aren't obvious

- **Adding a service:** follow the existing pattern — `container_name: dev-stack-<name>`, `restart: unless-stopped`, `networks: [dev-stack-network]`, a named volume declared under top-level `volumes:` if it persists data, and `depends_on` for viewers. A new web UI takes the next free 79xx host port (its README fallback goes in 791x). Then update every relevant README section: Features list, Services section, Connection Details / "Web Management Interfaces", and the Troubleshooting alternate-port list (keep alternate ports from colliding with real ones).
- **Elasticvue ↔ Elasticsearch coupling:** Elasticvue runs in the user's browser and calls `http://localhost:9200` directly, so Elasticsearch has `http.cors.*` env vars whose `allow-origin` must match Elasticvue's host port (7903). Change one, change the other.
- **Opt-in profiles:** Kibana and APM Server are in the `apm` profile so they don't start (or restart at boot) with the core stack. Put any other heavy, occasionally used service behind a profile too, and keep the README's start commands in sync.
- **Elastic version lockstep (ES / Kibana / APM Server):** all three images must use the same version tag, and all three are pulled from `docker.elastic.co` (Docker Hub's `elasticsearch` image falls behind on new patches). Kibana refuses to start against an older Elasticsearch, so a major bump always moves all three. A major upgrade also needs every index created on the previous major (check `GET _migration/deprecations` for critical items first). Don't drop below 8.15: the stack runs with ES security disabled, so Kibana Fleet is unavailable ("Kibana security must be enabled to use Fleet") and can't install the APM integration package. From 8.15, ES's built-in `apm-data` plugin installs the APM templates and pipelines instead. On older versions, APM Server stays at `publish_ready: false`. The ES data volume upgrades in place and can't be downgraded.
- **MySQL init scripts:** `./mysql-init` is mounted to `/docker-entrypoint-initdb.d` and its `.sql` files run in alphabetical order **only when the `mysql_data` volume is empty**. Re-importing requires `docker compose down -v` (destroys all service volumes) or removing just the MySQL volume. The local `mysql-init/*.sql` dumps are gitignored and very large (multiple GB) — never read them whole or try to commit them.
- **User-creation template:** the tracked example lives at `mysql-init-example/99_init_user.sql.example` (moved in a refactor). The README and `.gitignore` still reference the old path `mysql-init/99_init-user.sql.example`; fix those if touching that area.
- **Postgres init scripts:** `./postgres-init` works like `mysql-init` (runs only on an empty `postgres_data` volume) but is tracked in git, because it only creates roles and empty databases; apps own their schema through their own migrations. To add a project's database to an existing volume, run its statements by hand with `docker compose exec postgres psql -U postgres`. Postgres 18+ keeps data under `/var/lib/postgresql/<major>/docker`, so the volume is mounted at `/var/lib/postgresql`; a major bump needs dump/restore.
- **Port 7908 is taken** by `local/claude-remote`'s `make dev` server, so pgweb is on 7909.
- Credentials (`root`/`rootpassword`, `postgres`/`postgres`, Elasticsearch security disabled) are intentional dev-only defaults.
