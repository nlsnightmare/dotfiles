---
name: ci
description: House GitLab CI and Docker conventions - docker-in-docker buildx pipeline with registry cache, test jobs that run inside the freshly built image, and a single PHP-FPM image that runs nginx, php-fpm, supervisor queue workers and cron together, with graceful shutdown. Use whenever writing, reviewing or changing .gitlab-ci.yml, Dockerfile, .dockerignore, run.sh/shutdown.sh, supervisor.conf, nginx.conf, laravel.cron or php-conf/*, or when setting up CI/CD, a pipeline, a container image or a build for a new project, even if the user just says "pipeline", "build" or "image".
---

## CI / Docker

Guiding idea: **the image is the artifact.** CI builds one image per master
commit, pushes it, and every later job runs _inside_ that image. Nothing is
built twice and tests exercise exactly what ships. Deployment happens outside
the pipeline (k8s); never add kubectl/helm jobs.

Pin every version — base images, services, composer, pie. No `latest` for
anything we pull, only for what we push.

### .gitlab-ci.yml

```yaml
image: docker:29.4.1
stages:
  - build
  - test

services:
  - docker:29.4.1-dind

variables:
  GIT_STRATEGY: fetch
  GIT_DEPTH: 1

  DOCKER_HOST: tcp://docker:2375
  DOCKER_BUILDKIT: 1
  DOCKER_TLS_CERTDIR: ""
  DOCKER_IMAGE_LATEST_TAG: $CI_REGISTRY_IMAGE:latest

before_script:
  - docker login -u $CI_REGISTRY_USER -p $CI_REGISTRY_PASSWORD $CI_REGISTRY

build the docker image:
  stage: build
  rules:
    - if: $CI_COMMIT_BRANCH == 'master'

  script:
    - docker buildx create --use
    - docker buildx build .
        --cache-from type=registry,ref=$CI_REGISTRY_IMAGE:buildcache
        --cache-to type=registry,ref=$CI_REGISTRY_IMAGE:buildcache,mode=max
        --tag $CI_REGISTRY_IMAGE:$CI_COMMIT_SHA
        --tag $DOCKER_IMAGE_LATEST_TAG
        --push
```

- Job names are plain sentences (`build the docker image`, `run all tests`).
- Every job is gated with `rules: - if: $CI_COMMIT_BRANCH == 'master'`.
- dind without TLS (`DOCKER_TLS_CERTDIR: ""`, port 2375); `docker` image and
  `dind` service always share the same version.
- Layer cache lives in the registry under the `buildcache` tag, `mode=max` so
  intermediate stages are cached too. Push both the SHA tag and `latest`.
- Shallow fetch (`GIT_DEPTH: 1`) — history is never needed.

Test jobs run in the built image, so they reset what the docker jobs need:

```yaml
static analysis:
  image: $DOCKER_IMAGE_LATEST_TAG
  stage: test
  rules:
    - if: $CI_COMMIT_BRANCH == 'master'

  before_script: []
  variables:
    GIT_STRATEGY: none
    DB_CONNECTION: "sqlite"
    DB_DATABASE: ":memory:"
    CACHE_DRIVER: "file"

  script:
    - cd /APP && ./vendor/bin/phpstan

run all tests:
  image: $DOCKER_IMAGE_LATEST_TAG
  stage: test

  rules:
    - if: $CI_COMMIT_BRANCH == 'master'

  before_script: []
  variables:
    GIT_STRATEGY: none
    MYSQL_HOST: mysql-service
    MYSQL_DATABASE: bc_social_test
    MYSQL_USERNAME: root
    MYSQL_ROOT_PASSWORD: root
    DB_HOST: mysql-service
    DB_DATABASE: $MYSQL_DATABASE
    DB_USERNAME: $MYSQL_USERNAME
    DB_PASSWORD: $MYSQL_ROOT_PASSWORD

  services:
    - name: mariadb:11.3
      alias: mysql-service

  script:
    - echo "[client]" > /etc/my.cnf || true
    - echo "skip-ssl=off" >> /etc/my.cnf || true
    - cd /APP && php artisan migrate && php artisan test
```

- `before_script: []` — no docker login inside the app image.
- `GIT_STRATEGY: none` — the code is already at `/APP`; always `cd /APP` first.
- Static analysis needs no real services: sqlite in memory, file cache.
- Tests get a real MariaDB service under a fixed alias and run `migrate`
  before `test`. The `/etc/my.cnf` lines stop the mysql client forcing SSL.

Repos that ship no image (docs, skills) only include GitLab's template:

```yaml
stages:
- test
- secret-detection
variables:
  SECRET_DETECTION_ENABLED: 'true'
secret_detection:
  stage: secret-detection
include:
- template: Security/Secret-Detection.gitlab-ci.yml
```

### Dockerfile

One image, one container: nginx + php-fpm + supervisor (queue workers) + cron.
Order layers from least to most frequently changing:

1. `FROM php:<exact>-fpm`.
2. `apt-get update -y -qq && apt-get install -y -qq ...` — system packages.
3. Packages that are no longer in the distro (wkhtmltox, libssl1.1) are vendored
   as `.deb` files in `docker/debs/` and installed through
   `RUN --mount=type=bind,source=docker/debs,target=/debs`, so they never end up
   in a layer. Finish with `rm -rf /var/lib/apt/lists/*`.
4. Core extensions: `docker-php-ext-configure` then
   `docker-php-ext-install -j$(nproc) ...`.
5. PECL extensions through pie, pinned:
   `ADD --chmod=0755 https://github.com/php/pie/releases/download/<v>/pie.phar /usr/local/bin/pie`
   then `RUN pie install vendor/ext && pie install ...`.
6. `php.ini-production` → `php.ini`, then overrides from `php-conf/`
   (`app.ini`, `opcache.ini` into `conf.d/`, `php-fpm.conf` as
   `/usr/local/etc/php-fpm.d/zz-app.conf` so it loads last). Validate with
   `php-fpm -t` in the same `RUN`.
7. Composer from the installer with `--version=<exact>`.
8. `WORKDIR /APP`. Copy only `composer.json composer.lock`, run
   `composer install --no-scripts --no-autoloader`, so the vendor layer is
   cached until dependencies change.
9. `COPY --chown=www-data:www-data . /APP`, then
   `composer dump-autoload --optimize --classmap-authoritative`.
10. `cp .env.testing .env` — the real config comes from the environment at
    runtime. `public/storage` is re-linked to `/storage/<app>` (a mounted volume).
11. Move `nginx.conf`, `supervisor.conf`, `laravel.cron` from the repo root to
    their system paths; register the cron with `crontab` and `chmod 0644`.
12. `EXPOSE 80`, `CMD ["sh", "/APP/run.sh"]`.

`.dockerignore` keeps `.git/` and `storage/logs/` out of the context.

### Runtime files (repo root)

- `run.sh` — start nginx, `php artisan optimize`, flush the cache
  (`php artisan tinker --execute 'cache()->flush()'`), fix `storage/logs`
  ownership, start `cron`, start `supervisord`, and run `php-fpm` **last in the
  foreground**: the container lives as long as php-fpm.
- `shutdown.sh` — the preStop hook. Order matters:
  1. `kill -TERM` supervisor — workers finish their current job and exit.
  2. `sleep 10` — keep serving until the pod leaves the service endpoints.
  3. `kill -QUIT` nginx — drain in-flight requests.
  4. Wait until both are gone (`kill -0` loop).
  5. `kill -QUIT` php-fpm last, since the container dies with it.

  It reads pids from `/APP/supervisord.pid`, `/run/nginx.pid` and
  `/run/php-fpm.pid`; keep those paths in sync with the configs.
- `supervisor.conf` — `queue:work redis --max-time=1800 --max-jobs=100`,
  `user=www-data`, `stopasgroup`/`killasgroup`, `stopwaitsecs=3600`. Workers
  recycle themselves so memory leaks never accumulate.
- `laravel.cron` — `* * * * * cd /APP && LOG_CHANNEL=jobs /usr/local/bin/php artisan schedule:run >> /var/log/cron.log 2>&1`.
- `nginx.conf` — `worker_processes auto`, epoll, `root /APP/public`,
  `try_files $uri $uri/ /index.php?$query_string`,
  `fastcgi_pass unix:/run/php-fpm.sock`, `server_tokens off`,
  `access_log off`, errors only.
- `php-conf/php-fpm.conf` — `pid = /run/php-fpm.pid`,
  `listen = /run/php-fpm.sock` with `listen.mode = 0666`, static-ish `pm`
  sizing, `pm.max_requests` to recycle children, slowlog with
  `request_slowlog_timeout = 2`.
  - Prefer the unix socket over TCP `localhost:9000`: nginx and php-fpm share
    the container, so the socket skips the TCP stack, avoids TIME_WAIT/
    ephemeral-port pileup, and never exposes php-fpm on the pod network. Only
    use TCP if nginx and php-fpm ever run in separate containers.
  - The base image's `php-fpm.d/docker.conf` sets `listen = 9000`; the
    `zz-app.conf` name makes ours load later and win. Keep that name.
  - Leave `listen.backlog` at its default (`-1` = kernel `somaxconn`, 4096).
    Raise it only if 502 "Resource temporarily unavailable" shows up under
    load: a full socket backlog rejects immediately instead of queueing.
- `php-conf/opcache.ini` — JIT on (`opcache.jit=1205`),
  `validate_timestamps=1` with `revalidate_freq=5`, `enable_cli=0`.

### When changing things

- Bumping PHP: change the `FROM` tag, then check every pie/PECL extension and
  composer platform requirements still build.
- New PHP extension: core ones go into `docker-php-ext-install`, PECL ones into
  `pie install`.
- New system binary that apt no longer ships: vendor the `.deb` under
  `docker/debs/` and bind-mount it.
- New long-running process: add a `[program:...]` to `supervisor.conf`, and a
  matching step to `shutdown.sh` if it must drain before nginx/php-fpm stop.
- New test dependency (redis, etc.): add it as a job `services:` entry with an
  `alias`, never install it into the image.
