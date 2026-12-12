# Docker Development Environment / Entorno Docker / Ambiente Docker

Choose your language: [English](#english) | [Español](#español) | [Português](#português)

For RC5, see the [upgrade notes](../CHANGELOG.md#upgrading-from-500-rc4) and the
[isolated developer guide](../docs/DOCKER_DEV.md). The analyses below describe
earlier snapshots of the Docker scripts.

Análisis técnico completo del script normal (español): [funcionamiento de docker.sh, construcción, configuración, almacenamiento y mantenimiento](ANALISIS_OPERATIVO_DOCKER_SH.md).

English translation: [complete operational analysis of docker.sh](ANALISIS_OPERATIVO_DOCKER_SH.en.md).

Análisis técnico completo del script de desarrollo (español): [funcionamiento de docker-dev.sh, compilación, Vite, gateway, persistencia, limpieza y limitaciones](ANALISIS_OPERATIVO_DOCKER_DEV_SH.md).

English translation: [complete operational analysis of docker-dev.sh](ANALISIS_OPERATIVO_DOCKER_DEV_SH.en.md).

Comparación y plan de mejoras (español): [normal y dev, recomendaciones separadas, normalización de directorios y migración de datos](COMPARACION_DOCKER_NORMAL_Y_DEV.md).

English translation: [comparison and improvement plan for normal and dev](COMPARACION_DOCKER_NORMAL_Y_DEV.en.md).

---

## English

This environment sets up the platform from the repository root using `docker-compose.yml` and `Docker/docker.sh`.

### 📋 Prerequisites
- **Docker Engine**: 24.0.0 or later
- **Docker Compose**: 2.24.0 or later (v2 plugin required; dev overlay uses Compose `!override`)
- **Git**: 2.30.0 or later
- Artifact verification requires `unzip` or `python3`, plus `sha256sum` or `shasum`.

### 🧙‍♂️ Docker Management Wizard (Recommended)

The easiest way to manage your environment is using the interactive Wizard. It provides real-time status, configuration management, and one-click actions with progress bars.

```bash
./Docker/docker.sh wizard
```

```bash
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  🐳 LA REFERENCIA PLATFORM - Docker Management Wizard
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⚙️  CURRENT CONFIGURATION:
  🆔 Project: laref
  🏷️  Prefix:  laref_
  🔌 Offset:  1000
  🏗️  Profile: lareferencia

📦 Platform Modules:
  core       [on ] 🟢
    └─ postgres        [⚡running]
    └─ solr            [⚡running]
    └─ harvester       [⚡running]
    └─ shell           [⚡running]
  vufind     [off] ⚪
    └─ vufind-db       [⭕off]
    └─ vufind-web      [⭕off]
  elastic    [off] ⚪
    └─ elasticsearch   [⭕off]
  watch      [off] ⚪
    └─ vufind-scss-watch [⭕off]

🛠️  GENERAL OPTIONS:
  1) 🚀 Start Platform (up --build)    5) 🏷️  Change SERVICE_PREFIX
  2) 🛑 Stop Platform (down)           6) 🔌 Change PORT_OFFSET
  3) 📦 Manage Modules (on/off)        7) 🏗️  Change BUILD_PROFILE
  4) 📝 View Logs (follow)             0) 🚪 Exit

🧪 MAINTENANCE OPTIONS:
  8) 🛠️  Run Init-DB (migrations)      9) 🧹 Reset Data (CLEAN ALL)

Select an option:
```

### 🚀 Key Features (v5.0)

**1. Maven Build Profiles**
Choose business logic by editing `Docker/.env` or via Wizard:
- `LR_BUILD_PROFILE=lareferencia` (Default)
- `LR_BUILD_PROFILE=ibict` (Includes DARK/PID worker)
- `LR_BUILD_PROFILE=rcaap` (Includes RCAAP specific logic)

**2. Flexible Config Overrides**
Use `Docker/config-overrides/` to inject beans/properties without modifying source code.

**3. Running Multiple Instances**
Run multiple isolated instances on the same server by configuring `SERVICE_PREFIX` and `SERVICES_PORT_OFFSET` (a multiple of 1000; offsets that land on another service's default port are rejected). Before building or recreating anything, `up` aborts if one of its host ports is already used by another project or host process, and warns when other installations are running (`LR_ALLOW_OTHER_INSTANCES=true` skips the confirmation).

---

## Español

Este entorno levanta la plataforma desde la raíz del repositorio usando `docker-compose.yml` y `Docker/docker.sh`.

### 📋 Requisitos Previos
- **Docker Engine**: 24.0.0 o superior
- **Docker Compose**: 2.24.0 o superior (se requiere plugin v2; el overlay dev usa `!override`)
- **Git**: 2.30.0 o superior
- Para verificar los artefactos se necesita `unzip` o `python3`, además de `sha256sum` o `shasum`.

### 🧙‍♂️ Asistente de Gestión Docker (Recomendado)

La forma más sencilla de gestionar su entorno es utilizando el Asistente interactivo. Proporciona estado en tiempo real, gestión de configuración y acciones con barras de progreso.

```bash
./Docker/docker.sh wizard
```

### 🚀 Características Clave (v5.0)

**1. Perfiles de Build Maven**
Seleccione la lógica de negocio editando `Docker/.env` o mediante el Asistente:
- `LR_BUILD_PROFILE=lareferencia` (Por defecto)
- `LR_BUILD_PROFILE=ibict` (Incluye worker DARK/PID)
- `LR_BUILD_PROFILE=rcaap` (Incluye lógica específica de RCAAP)

**2. Sobrescritura Flexible de Configuración**
Use `Docker/config-overrides/` para inyectar beans o propiedades sin modificar el código fuente.

**3. Ejecución de Múltiples Instancias**
Ejecute múltiples instancias aisladas configurando `SERVICE_PREFIX` y `SERVICES_PORT_OFFSET` (un múltiplo de 1000; se rechazan desplazamientos que caen en el puerto por defecto de otro servicio). Antes de construir o recrear nada, `up` aborta si alguno de sus puertos ya está en uso por otro proyecto o proceso del host, y avisa cuando hay otras instalaciones en ejecución (`LR_ALLOW_OTHER_INSTANCES=true` omite la confirmación).

---

## Português

Este ambiente levanta a plataforma a partir da raiz do repositório usando `docker-compose.yml` e `Docker/docker.sh`.

### 📋 Pré-requisitos
- **Docker Engine**: 24.0.0 ou superior
- **Docker Compose**: 2.24.0 ou superior (necessário plugin v2; o overlay dev usa `!override`)
- **Git**: 2.30.0 ou superior
- A verificação dos artefatos requer `unzip` ou `python3`, além de `sha256sum` ou `shasum`.

### 🧙‍♂️ Assistente de Gerenciamento Docker (Recomendado)

A maneira mais fácil de gerenciar seu ambiente é usando o Assistente (Wizard) interativo. Ele oferece status em tempo real, gerenciamento de configuração e ações com barras de progresso.

```bash
./Docker/docker.sh wizard
```

### 🚀 Novidades e Recursos (v5.0)

**1. Perfis de Build Maven**
Escolha a lógica de negócio editando o arquivo `Docker/.env` ou via Assistente:
- `LR_BUILD_PROFILE=lareferencia` (Padrão)
- `LR_BUILD_PROFILE=ibict` (Inclui o worker DARK/PID)
- `LR_BUILD_PROFILE=rcaap` (Inclui lógica específica da RCAAP)

**2. Sobrescritas de Configuração Flexíveis**
Use o diretório `Docker/config-overrides/` para injetar beans ou propriedades sem modificar o código-fonte.

**3. Execução de Múltiples Instâncias**
Rode múltiplas instâncias isoladas configurando as variáveis `SERVICE_PREFIX` e `SERVICES_PORT_OFFSET` (um múltiplo de 1000; deslocamentos que caem na porta padrão de outro serviço são recusados). Antes de construir ou recriar qualquer coisa, o `up` aborta se alguma de suas portas já estiver em uso por outro projeto ou processo do host, e avisa quando há outras instalações rodando (`LR_ALLOW_OTHER_INSTANCES=true` pula a confirmação).

Cada checkout tem um único `Docker/volume`: o primeiro projeto Compose que sobe passa a ser o dono dos dados (`Docker/volume/.lr-instance`). Se o `SERVICE_PREFIX` mudar no mesmo checkout, `up`/`start`/`restart`/`init-db` recusam rodar para que dois projetos não compartilhem bancos e índices; uma segunda instalação precisa de um checkout próprio. O `reset-data` libera a posse.

Os comandos que alteram estado (`up`, `build`, `reset-data`, backup...) rodam um por vez por checkout (`Docker/.docker.sh.lock`); um segundo comando espera até `LR_LOCK_WAIT` segundos. Consultas (`ps`, `logs`, `health`, `modules status`) não esperam e nunca gravam no `Docker/.env`.

**4. Suporte a Solr Externo**
Conecte-se a uma instância existente do Solr configurando `SOLR_EXTERNAL_URL` no `Docker/.env` ou via Assistente. Quando configurado, o `docker.sh` adiciona `docker-compose.external-solr.yml` (remove a dependência `solr` dos serviços, então o container local nunca sobe) e todas as aplicações recebem a URL por `LR_SOLR_URL` (compose e `Docker/config-overrides`). Os cores `oai` e `biblio` precisam existir no Solr externo.

**5. Portas e credenciais**
Solr, MariaDB (VuFind) e Elasticsearch publicam suas portas só em `127.0.0.1` (`LR_IP_INFRA` muda isso). As senhas dos bancos vêm de `LR_DB_PASSWORD`, `VUFIND_DB_PASSWORD` e `VUFIND_DB_ROOT_PASSWORD` (vazio = padrões históricos); elas valem quando o banco é criado.

---

## 🛠️ Main Commands / Comandos

```bash
./Docker/docker.sh wizard              # Start the interactive UI
./Docker/docker.sh build               # Clean Maven build + verified image manifests
./Docker/docker.sh up                  # Start services (CLI mode)
./Docker/docker.sh down                # Stop and remove containers
./Docker/docker.sh reset-data          # DESTRUCTIVE: clears Docker/data and the volumes of this project, removes its containers and DELETES cloned modules — except modules with uncommitted/unpushed work (asks to type RESET)
./Docker/docker.sh init-db             # Run database migrations
./Docker/docker.sh postgres status     # PostgreSQL data/image versions and migration state
```

### Docker upgrade and backup guide

**Build verification.** After a Java build, check each application's
`target/docker-build-info.properties` for the profile, image tag, application
SHA-256 and module revisions. A `-dirty` suffix means tracked files changed
locally. Packaging stops if the embedded dARK JAR fails verification.

**Ports and Solr.** Solr, VuFind's MariaDB and Elasticsearch bind to
`127.0.0.1` by default. Set `LR_IP_INFRA` in `Docker/.env` to the required
host interface if another machine needs access. With `SOLR_EXTERNAL_URL`
configured, the first build, `init-db` and `lrshell-interactive` use the
external server. Make sure the required cores are available there.

**Database credentials.** GitGuardian flagged the historical VuFind password
default in [PR #117](https://github.com/lareferencia/lareferencia-platform/pull/117#issuecomment-7629177054).
This default was already public. The alert does not establish which credentials
an installation uses. Empty `LR_DB_PASSWORD`, `VUFIND_DB_PASSWORD` and
`VUFIND_DB_ROOT_PASSWORD` settings retain the historical defaults.
Use installation-specific values when initializing a database. For existing
volumes, changing `Docker/.env` alone does not change database passwords.
Coordinate any rotation with the corresponding database accounts and clients.

**Volume ownership.** The first Compose project to start records its name in
`Docker/volume/.lr-instance`. Changing `SERVICE_PREFIX` does not transfer
ownership. Use separate checkouts for independent installations. The owner's
`reset-data` deletes the mapped data and releases the volume. It keeps modules
with local changes, stashes or commits outside remote-tracking branches.
The check works offline, so even a published tag can keep a module if no
remote-tracking branch contains its commit.

**Backups.** See [Backups and recovery](../docs/BACKUP_RESTORE.md) for
the contents of each backup and how to verify a restore.
Run commands from the platform root. Choose a destination
outside the checkout. The database plan dumps PostgreSQL and, when running,
VuFind's MariaDB. It does not stop applications.

```bash
./Docker/docker.sh backup-db /srv/backups/lareferencia
./Docker/docker.sh backup-db --schedule /srv/backups/lareferencia
./Docker/docker.sh backup-db --status
./Docker/docker.sh backup-db --unschedule
```

The schedule runs daily between 03:00 and 03:59 using cron or a systemd user
timer. If the current crontab cannot be read, fix access before retrying.
An inactive timer will not run.

To configure full snapshots, open **Wizard → Data & Databases → System Backup
→ Full Backup Plan**. This plan pauses services that write to the volumes.

Both plans reserve a new folder before writing. If the name already exists,
check the destination and retry with a new timestamp (one second for dumps,
one minute for snapshots). Scheduled cleanup uses a seven-day retention
setting and checks the checkout path and backup type in `.lr-backup`.
Unmarked directories and backups from other checkouts are left in place.

### 🐘 PostgreSQL 14 → 17

The default image is `postgres:17-alpine3.23`. PostgreSQL cannot open data
created by an older major version, so on servers with PostgreSQL 14 data
`up`/`start`/`init-db` stop with an explanation instead of starting the
container. The wizard asks what to do before starting the platform:

- **Migrate** (`./Docker/docker.sh postgres upgrade`): stops the platform,
  dumps every database with a temporary PostgreSQL 14 container, restores into
  PostgreSQL 17 and compares the row count of every table. The PostgreSQL 14
  directory is kept untouched in
  `Docker/volume/lareferencia/postgres/pg14-backup-<timestamp>/`. Any failure
  restores PostgreSQL 14 automatically.
- **Keep PostgreSQL 14 for now**: pins `LR_POSTGRES_IMAGE=postgres:14.15-alpine`
  in `Docker/.env`. Migrate later from the wizard (🐘 PostgreSQL).

Afterwards:

- **Rollback** (`./Docker/docker.sh postgres rollback` or wizard → 🐘 PostgreSQL)
  restores the preserved PostgreSQL 14 directory. Data changed while running 17
  stays only in the set-aside `pg17-rolledback-<timestamp>/` directory.
- **Cleanup**: after `LR_PG_LEGACY_RETENTION_SECONDS` (default `2592000` = 30
  days) the wizard shows exactly which directory will be deleted and which one
  is kept, and asks before removing the PostgreSQL 14 copy
  (`./Docker/docker.sh postgres remove-legacy` does the same from the CLI).

Application images require the build manifest generated by `docker.sh build`.
For the harvester, the build also verifies that the nested
`lareferencia-dark-lib` JAR has the same SHA-256 as the reactor output; this
prevents packaging a stale library from `target/`.

### 🔎 Solr cores (Solr 9.11.0)

Each module owns its core; Docker only copies, installs and persists it:

| Core | Source (never edited by Docker) |
|---|---|
| `oai` | `lareferencia-oai-pmh/solr.core/oai/` |
| `biblio` | `vufind/solr/vufind/biblio/` — the same `./vufind` checkout VuFind web runs from (vector fields come from VuFind itself) |
| jars, import | `vufind/solr/vufind/jars/`, `vufind/import/` (same checkout) |

`Docker/solr/stage-cores.sh` copies them byte for byte into `Docker/solr/{cores,jars,import}`
(generated, git-ignored, bind-mounted read-only into the container) and records repository,
revision and local-change state of each source in `Docker/solr/cores/build-info.properties`.
Missing checkouts are cloned first (VuFind from `VUFIND_REPO_URL`/`VUFIND_REF`, even when the
VuFind web module is disabled). A `./vufind` that differs from the `VUFIND_REPO_URL`/`VUFIND_REF`
configured in `Docker/.env` is reported as a warning; `LR_SOLR_VUFIND_CHECK=strict` makes it stop.

#### Switching to a published release

Once the RC5 tag is published, run these commands from a clean source workspace.
Review the [upgrade notes](../CHANGELOG.md#upgrading-from-500-rc4) before starting
the upgraded stack.

```bash
./Docker/docker.sh down     # or stop
./githelper switch 5.0.0-rc5 # aligns platform module commits to the published lock
./Docker/docker.sh up
```

For a development branch, use the explicit githelper development commands instead
of advancing a frozen release with git pull. VuFind is managed separately from the
platform lock; its configured source is still checked during Solr staging. See
[the workspace guide](../githelper.md).

On every start Solr brings each core up to date by itself, when that is safe for its index
(previous `conf/` always kept in `<core>/conf.bak.<timestamp>/`):

| Situation | What happens at start |
|---|---|
| core missing | installed |
| `solrconfig.xml`/other files changed, schema unchanged | applied, index kept |
| schema changed compatibly (fields/types added or removed), or the core is empty | applied, index kept; `REINDEX REQUIRED` + `<core>/.lr_reindex_required` when it already had documents |
| schema **incompatible** with the documents already indexed (an existing field/type redefined, e.g. the old `Trie*` → `*PointField` of `oai`) | **kept**: the core keeps its current configuration and data and keeps working; `SCHEMA MIGRATION PENDING` + `<core>/.lr_migration_pending` |

Lucene cannot index a field with another type than the one already in the index, so an
incompatible schema can only be installed on an empty index followed by a reindex. Do it when
convenient (the core is empty until reindexed):

```bash
./Docker/docker.sh solr migrate   # stops Solr, new schema + empty index, starts Solr
```

or set `LR_SOLR_SCHEMA_MIGRATION=rebuild` in `Docker/.env` to have the next start do it.
The **wizard** asks before 🚀 Start / 🔄 Rebuild & Start, like the PostgreSQL upgrade:
*📌 Keep the current Solr schema for now* (default, no downtime) or *⬆️ Migrate after starting*
(explained and confirmed first); the **🔎 Solr** menu entry shows
`[schema migration available: <cores>]` and migrates on request.
`./Docker/docker.sh solr status` lists pending migrations and reindexes. The old
index is kept in `<core>/previous-index-<timestamp>/`. Then run the networks' indexing actions in
full (not incremental) — xOAI indexing for `oai`, frontend/VuFind indexing for `biblio` — from the
Admin Web or `POST /api/v5/networks/{id}/commands` with `{"actionName": "...", "incremental": false}`,
and delete `<core>/.lr_reindex_required`.

`SOLR_UPDATE_CONFIG=false` disables the automatic update (start only warns).

#### Commands

```bash
./Docker/docker.sh solr stage          # modules → Docker/solr (no container change)
./Docker/docker.sh solr update-config  # stage + update now (as at start), reload; exit 3 if a migration is pending
./Docker/docker.sh solr migrate        # install pending incompatible schemas with an empty index
./Docker/docker.sh solr verify         # modules == staging == installed? pending migration/reindex
./Docker/docker.sh solr status         # staged sources, pending migrations and reindexes (read-only)
```

**Rollback**: stop Solr; in `Docker/volume/solr/data/<core>/` put `conf.bak.<timestamp>` back as
`conf` and, after a migration, move the contents of `previous-index-<timestamp>/` back
(`oai`: `data/index`, `data/tlog`; `biblio`: `index`, `tlog` — its dataDir is the core directory);
start Solr with `SOLR_UPDATE_CONFIG=false` until the module versions are reverted too.

### 🧹 Image cleanup

Only La Referencia images are touched — never other projects on the same Docker:

- **After every build**: images of older builds of *this installation* are
  removed, keeping the current one and the previous `LR_IMAGE_KEEP_PREVIOUS`
  (default 1, read from `Docker/.image-tags`), plus dangling images of this
  compose project.
- **`./Docker/docker.sh prune`** (wizard: 🧹 Prune Old La Referencia Images):
  every previous build of this installation.
- Images in use by a container and the Maven dependency volume (`lr-maven-cache`)
  are always kept. Docker's build cache is shared by every project on the host,
  so it is never pruned automatically (`docker builder prune` does it manually,
  for all projects).

### 🧪 Tests (`docker.sh` itself)

```bash
./Docker/tests/run.sh              # lint + unit + contract tests (~1 min)
./Docker/tests/run.sh lint         # bash -n, shellcheck, undefined namespace::functions
./Docker/tests/run.sh unit         # real stage-cores.sh / Solr entrypoint on fixture repos
./Docker/tests/run.sh contract -f reset   # only tests whose name matches
UPDATE_SNAPSHOTS=1 ./Docker/tests/run.sh contract   # accept intended changes
```

Contract tests run the real `docker.sh` inside a disposable copy of the
project with fake `docker`, `git`, `githelper` and build scripts that only
record what they were asked to do: nothing touches your checkout, `.env`,
the Docker daemon or the network. Each command's calls are compared with
`Docker/tests/contract/snapshots/*.log` — review changes there with
`git diff`. bats and shellcheck are downloaded on first use (pinned,
checksum-verified) into `Docker/tests/.bin`.

## 🌐 Endpoints

- VuFind: `http://localhost:8080`
- Harvester (Admin Web at `/admin/`, Dashboard at `/dashboard/`, Swagger UI at `/api/v5/docs`): `http://localhost:8090` in standard Compose; Docker Dev exposes only the host-separated gateway.
- Entity REST (Swagger at `/swagger`): `http://localhost:8094`
- OAI-PMH: `http://localhost:8096` (host port; the container serves on 8092 — service starts only with the `oai` profile)
- Solr Admin: `http://localhost:8983/solr` (loopback only, see `LR_IP_INFRA`)
- Elasticsearch: `http://localhost:9200` (loopback only, see `LR_IP_INFRA`)

Host ports come from the `LR_PORT_*` variables in `Docker/.env` (the dev wizard uses `81xx` by default — see [DOCKER_DEV.md](../docs/DOCKER_DEV.md)).
