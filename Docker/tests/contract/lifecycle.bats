#!/usr/bin/env bats
# up / down / start / stop / restart: which services and compose profiles are used.

load ../helpers/sandbox

setup_file() { sandbox::build_template; }
setup()      { sandbox::create; }

@test "up: images already built → only 'compose up' of the enabled modules" {
  docker_sh up
  assert_success
  refute_called "compose build"
  refute_called "mvn clean package"
  assert_snapshot up
}

@test "up: missing images on first run → pull modules, build everything, init db, up --build" {
  export FAKE_IMAGES=none
  docker_sh up
  assert_success
  assert_output_contains "First-time run or missing Docker images detected"
  assert_called "githelper pull"
  assert_called "mvn clean package"
  assert_called "up -d --remove-orphans --force-recreate --build"
  assert_snapshot up-first-run
}

@test "up --build --no-cache: rebuilds without cache and keeps the modules as they are" {
  docker_sh up --build --no-cache
  assert_success
  refute_called "githelper pull"
  assert_called "build --no-cache"
  assert_snapshot up-build-no-cache
}

@test "up <service>: only the requested service" {
  docker_sh up solr
  assert_success
  assert_called "up -d --remove-orphans solr"
  refute_called "harvester"
}

@test "up --prefix/--offset: saved in .env and used for the project name and ports" {
  docker_sh up --prefix=mylr --offset=1000
  assert_success
  [ "$(env_get SERVICE_PREFIX)" = "mylr" ]
  [ "$(env_get SERVICES_PORT_OFFSET)" = "1000" ]
  [ "$(env_get COMPOSE_PROJECT_NAME)" = "mylr" ]
}

@test "down: every module profile, so disabled modules are removed too" {
  docker_sh down
  assert_success
  assert_snapshot down
}

@test "down v: also removes named volumes" {
  docker_sh down v
  assert_success
  assert_called "down --remove-orphans --volumes"
}

@test "start / stop / restart: enabled modules by default" {
  local action
  for action in start stop restart; do
    : > "${FAKE_LOG}"
    docker_sh "${action}"
    assert_success
    assert_snapshot "${action}"
  done
}

@test "start <services>: only those services" {
  docker_sh start solr harvester
  assert_success
  assert_called "start solr harvester"
}

@test "unknown command: prints the help and fails" {
  docker_sh no-such-command
  assert_failure
  assert_output_contains "Usage"
  [ ! -s "${FAKE_LOG}" ]
}

# The image tag is <profile>-<checkout hash>-<commit>. After a `git pull` the
# commit changes, and `up` must look for images of the NEW commit (the tag
# saved in .env by the previous run is stale).

@test "up after a new commit: images of the previous commit are not enough → build" {
  env_set LR_IMAGE_TAG lareferencia-0000000-oldcomm
  export FAKE_IMAGES="oldcomm"                              # only old images exist
  : > "${FAKE_LOG}"
  docker_sh up
  assert_success
  assert_output_contains "missing Docker images detected"
  assert_called "image inspect lareferencia/solr:lareferencia-<HASH>-<COMMIT>"
  [ "$(env_get LR_IMAGE_TAG)" = "$(current_image_tag)" ]
}

@test "up: images of the current commit exist → no build" {
  export FAKE_IMAGES="$(current_image_tag)"
  docker_sh up
  assert_success
  refute_called "mvn clean package"
  assert_called "image inspect lareferencia/solr:lareferencia-<HASH>-<COMMIT>"
}

@test "up: image download timed out → compose up is repeated" {
  docker_sh up --prefix=x            # creates .env
  env_set DOCKER_NETWORK_RETRY_DELAY 0
  : > "${FAKE_LOG}"
  export FAKE_NET_FAIL=" up -d" FAKE_NET_FAILURES=1
  docker_sh up
  assert_success
  [ "$(calls | grep -c ' up -d')" -eq 2 ]
}

# --- one project per Docker/volume (H04) ---------------------------------------------

@test "up: the first project to start owns Docker/volume" {
  docker_sh up
  assert_success
  [ "$(cat "${SANDBOX_ROOT}/Docker/volume/.lr-instance")" = "lareferencia-$(sandbox_hash)" ]
}

@test "up with another SERVICE_PREFIX on the same data → refused before anything runs" {
  docker_sh up
  assert_success
  : > "${FAKE_LOG}"
  docker_sh up --prefix=other
  assert_failure
  assert_output_contains "belongs to compose project 'lareferencia-$(sandbox_hash)'"
  refute_called " up -d"
  refute_called " build"
}

@test "start / restart / init-db check the data owner too" {
  echo "someone-else" > "${SANDBOX_ROOT}/Docker/volume/.lr-instance"
  local cmd
  for cmd in start restart init-db; do
    docker_sh "${cmd}"
    assert_failure
    assert_output_contains "belongs to compose project 'someone-else'"
  done
  refute_called " start"
  refute_called " restart"
}

@test "reset-data --yes as another project → refused, data and marker preserved" {
  echo "project-a" > "${SANDBOX_ROOT}/Docker/volume/.lr-instance"
  mkdir -p "${SANDBOX_ROOT}/Docker/volume/postgres"
  echo "precious" > "${SANDBOX_ROOT}/Docker/volume/postgres/test-data"
  : > "${FAKE_LOG}"

  docker_sh reset-data --yes
  assert_failure
  assert_output_contains "belongs to compose project 'project-a'"

  [ "$(cat "${SANDBOX_ROOT}/Docker/volume/.lr-instance")" = "project-a" ]
  [ "$(cat "${SANDBOX_ROOT}/Docker/volume/postgres/test-data")" = "precious" ]
  [ -d "${SANDBOX_ROOT}/lareferencia-core-lib" ]
  refute_called " down"
  refute_called "run --rm"
}

@test "reset-data (interactive) as another project → refused before the confirmation" {
  echo "project-a" > "${SANDBOX_ROOT}/Docker/volume/.lr-instance"
  docker_sh_input "RESET" reset-data
  assert_failure
  assert_output_contains "belongs to compose project 'project-a'"
  refute_output_contains "Type RESET to confirm"
  [ "$(cat "${SANDBOX_ROOT}/Docker/volume/.lr-instance")" = "project-a" ]
}

@test "reset-data releases the ownership of Docker/volume" {
  docker_sh up
  docker_sh reset-data --yes
  assert_success
  [ ! -e "${SANDBOX_ROOT}/Docker/volume/.lr-instance" ]
}

# --- one operation at a time (H26) ---------------------------------------------------

@test "a changing command waits for the lock and gives up after LR_LOCK_WAIT" {
  env_set LR_LOCK_WAIT 1
  mkdir "${SANDBOX_ROOT}/Docker/.docker.sh.lock"
  sleep 300 & local holder=$!
  echo "${holder} up --build" > "${SANDBOX_ROOT}/Docker/.docker.sh.lock/owner"
  docker_sh up
  kill "${holder}" 2>/dev/null || true
  assert_failure
  assert_output_contains "Another docker.sh operation is still running: ${holder} up --build"
  refute_called " up -d"
}

@test "a lock left by a dead process is taken over" {
  mkdir "${SANDBOX_ROOT}/Docker/.docker.sh.lock"
  echo "999999 up" > "${SANDBOX_ROOT}/Docker/.docker.sh.lock/owner"
  docker_sh up
  assert_success
  [ ! -e "${SANDBOX_ROOT}/Docker/.docker.sh.lock" ]
}

@test "queries do not wait for the lock" {
  env_set LR_LOCK_WAIT 1
  mkdir "${SANDBOX_ROOT}/Docker/.docker.sh.lock"
  echo "$$ up --build" > "${SANDBOX_ROOT}/Docker/.docker.sh.lock/owner"
  docker_sh ps
  assert_success
  docker_sh modules status
  assert_success
  rm -rf "${SANDBOX_ROOT}/Docker/.docker.sh.lock"
}

@test "reset-data re-invokes docker.sh (down) without deadlocking on its own lock" {
  docker_sh reset-data --yes
  assert_success
  assert_called " down --remove-orphans --volumes"
  [ ! -e "${SANDBOX_ROOT}/Docker/.docker.sh.lock" ]
}

# --- external Solr (H07) ---------------------------------------------------------------

@test "external Solr: compose gets the override file and the URL, solr is never started" {
  env_set SOLR_EXTERNAL_URL "http://search.example.org:8983/solr/"
  docker_sh up harvester
  assert_success
  assert_called "-f <ROOT>/docker-compose.yml -f <ROOT>/docker-compose.external-solr.yml"
  refute_called "up -d --remove-orphans harvester solr"
}

# Any compose `up` that names the local solr service.
refute_solr_started() {
  if grep -E ' up( |$)' "${FAKE_LOG}" | grep -Eq '[[:space:]]solr( |$)'; then
    echo "--- calls ---"; cat "${FAKE_LOG}"
    false
  fi
}

# External Solr on this host, on the local Solr port (8983).
with_external_solr_on_local_port() {
  env_set SOLR_EXTERNAL_URL "http://host.docker.internal:8983/solr"
  export FAKE_LISTEN="8983"
}

@test "external Solr, first up with missing images: init without the local solr" {
  with_external_solr_on_local_port
  export FAKE_IMAGES=none
  docker_sh up
  assert_success
  assert_called "mvn clean package"
  assert_called "--profile tools up -d postgres"
  assert_called "run --rm -T --no-deps shell"
  refute_solr_started
}

@test "external Solr, init-db: starts only postgres, the Shell runs" {
  with_external_solr_on_local_port
  docker_sh init-db
  assert_success
  assert_called "--profile tools up -d postgres"
  assert_called "run --rm -T --no-deps shell"
  refute_solr_started
}

@test "external Solr, interactive Shell: starts only postgres, the Shell runs" {
  with_external_solr_on_local_port
  docker_sh lrshell-interactive
  assert_success
  assert_called "up -d postgres"
  assert_called "run --rm -e SHELL_IDLE=false shell"
  refute_solr_started
}

@test "local Solr: init-db and the interactive Shell still start postgres and solr" {
  docker_sh init-db
  assert_success
  assert_called "--profile tools up -d postgres solr"
  : > "${FAKE_LOG}"
  docker_sh lrshell-interactive
  assert_success
  assert_called "up -d postgres solr"
}

@test "local Solr: no override file" {
  docker_sh up
  assert_success
  refute_called "docker-compose.external-solr.yml"
}

# --- VuFind checkout in a non-empty directory (H14) ----------------------------------

@test "VuFind missing but vufind/ not empty (compose mountpoints): cloned beside it and merged" {
  rm -f "${SANDBOX_ROOT}/vufind/composer.json"
  mkdir -p "${SANDBOX_ROOT}/vufind/local/docker/config"
  echo "kept" > "${SANDBOX_ROOT}/vufind/local/docker/config/site.ini"
  docker_sh up vufind-web
  assert_success
  assert_output_contains "cloning beside it and merging"
  [ -f "${SANDBOX_ROOT}/vufind/composer.json" ]
  [ "$(cat "${SANDBOX_ROOT}/vufind/local/docker/config/site.ini")" = "kept" ]
  [ -z "$(find "${SANDBOX_ROOT}" -maxdepth 1 -name '.vufind-clone.*')" ]
}

@test "VuFind: a git checkout without composer.json is not touched" {
  rm -f "${SANDBOX_ROOT}/vufind/composer.json"
  mkdir -p "${SANDBOX_ROOT}/vufind/.git"
  docker_sh up vufind-web
  assert_failure
  assert_output_contains "holds a git checkout without composer.json"
  refute_called "git clone"
}
