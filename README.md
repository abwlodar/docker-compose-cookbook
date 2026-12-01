# docker

docker compose files for my home server. each service lives in its own directory with a `docker-compose.yml` and a `.env.example`.

## setup

```
cp .env.example .env
# edit .env with your values
docker compose up -d
```

do this in each service directory you want to run.

## services

all services share a single external docker network (configured via `DOCKER_MY_NETWORK` in `.env`). caddy handles reverse proxying with automatic tls via cloudflare dns.

| service | description |
|---------|-------------|
| autobrr | torrent automation |
| caddy | reverse proxy + tls |
| cloudflared | cloudflare tunnel |
| dashdot | server dashboard |
| archicord | discord archive: messages, threads, files (deduplicated), members, dms; web ui + admin |
| discord-mirror | archicord v1, stopped since 2026-12-01 (replaced by archicord, data kept) |
| firefly | personal finance manager |
| homarr | home page |
| homebox | inventory management |
| immich | photo management |
| jellyfin | media server |
| monica | personal crm |
| monitoring | prometheus + node-exporter host metrics, grafana on demand |
| prowlarr | indexer manager |
| qbitwebui | qbittorrent web interface |
| qbittorrent | torrent client |
| radarr | movie management |
| rarbg | rarbg selfhosted |
| recyclarr | trash guides sync |
| rest-server | restic backend for laptops (backed up by backrest) |
| slskd | soulseek client |
| sonarr | tv management |
| stirling-pdf | pdf tools |
| streamyfin-optimized-server | streamyfin transcoding |
| tubearchivist | youtube archiver |
| wud | container update monitoring + auto-updates |

## network

create the shared network before starting any services:

```
docker network create caddy
```

## ports

webui ports are internal-only (`expose`), accessible only within the docker network for caddy to proxy. only external-facing ports are published:

- **caddy**: 80, 443 (entry point)
- **qbittorrent**: 6881 (torrent peer connections)
- **slskd**: 50300 (soulseek listen port)
- **rest-server**: 8000 (restic backend, laptops reach it over tailscale as `http://homeserver:8000`)

everything else stays inside the network.

## notes

- caddy uses `{$VAR}` syntax in the caddyfile to load the domain and secrets from its `.env`
- the caddyfile expects a cloudflare api token for acme dns challenge
- all services are accessed via `<service>.<domain>` subdomains
- wud watches every container and auto-updates them by rewriting the image tag
  in each service's own `docker-compose.yml` (backed up as `.back`) before
  recreating it. databases are labelled `wud.watch=false` so they are left alone.
  add that label to any other container you want to keep pinned
- `update.sh` only pulls and recreates stacks that are currently running. a
  stack taken down with `docker compose down` stays down; update it by hand
- monitoring scrapes the host (node-exporter) into prometheus. grafana is
  behind a compose profile so it does not run by default: start it with
  `docker compose --profile grafana up -d`. the datasource and dashboards are
  provisioned from files in `monitoring/` and are in git; only the databases
  are not
- discord-mirror stores every attachment once: the app sha-256 hashes each
  download and points duplicates at the existing file, and a nightly rdfind
  pass hardlinks anything identical that slipped through. attachments go to
  `/mnt/sdb1`. it is built from a pinned commit of the fork
  github.com/abwlodar/DiscordDataMirror (fixes plus channel filter, profile
  popout, daily report); update by changing the commit in `x-build.context`,
  then `docker compose build && docker compose up -d`
- prometheus keeps 2 years or 15 gb, whichever comes first. node is scraped
  at 60s rather than 30s to keep that affordable
- prometheus sits behind the caddyfile's basic auth: it has no auth of its own
  and runs with `--web.enable-lifecycle`. grafana has its own login instead
- caddy's own metrics are off. they live on its admin api, and exposing that on
  the shared network would let any container reconfigure the reverse proxy
- cadvisor is commented out in `monitoring/docker-compose.yml`. it is the least
  reliable piece under rootless docker and by far the largest source of metric
  volume; uncomment it and its job in `prometheus.yml` if you want per-container
  cpu/memory
- rest-server holds the laptops' restic repos on `/mnt/sdb1/restic-repos/laptops`,
  one htpasswd user per machine (`--private-repos`, a laptop only sees its own
  repo). the clients only back up and forget; prune and check run in backrest on
  the host against the same directory, and the whole directory is part of the
  nightly `daily-backups-b2` plan, so the laptops get an offsite copy for free.
  add a machine with
  `docker exec -i rest-server htpasswd -B -i /data/.htpasswd <name>` (password on stdin)
  and `docker restart rest-server`
