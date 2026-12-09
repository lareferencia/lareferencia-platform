#!/usr/bin/env bats
# reset-data: deletes exactly the mapped data directories and cloned modules.

load ../helpers/sandbox

setup_file() { sandbox::build_template; }
setup()      { sandbox::create; }

data_files() {
  ( cd "${SANDBOX_ROOT}/Docker" && find data volume -type f | sort )
}

@test "reset-data --yes: wipes data, keeps .gitkeep, removes cloned modules" {
  touch "${SANDBOX_ROOT}/keep-me.txt"
  mkdir -p "${SANDBOX_ROOT}/vufind/local/docker/config" "${SANDBOX_ROOT}/vufind/local/docker/cache"
  touch "${SANDBOX_ROOT}/vufind/local/docker/.installed" "${SANDBOX_ROOT}/vufind/local/docker/httpd-vufind.conf"
  docker_sh reset-data --yes
  assert_success

  # only the placeholders survive
  run data_files
  [ -z "$(printf '%s\n' "${output}" | grep -v '/\.gitkeep$')" ] || { echo "${output}"; false; }
  [ -n "$(printf '%s\n' "${output}" | grep '/\.gitkeep$')" ]

  # cloned Java modules are gone, everything else stays
  [ ! -d "${SANDBOX_ROOT}/lareferencia-core-lib" ]
  [ -f "${SANDBOX_ROOT}/keep-me.txt" ]
  [ -f "${SANDBOX_ROOT}/Docker/docker.sh" ]
  [ -f "${SANDBOX_ROOT}/vufind/composer.json" ]
  # VuFind runtime dir (root-owned mountpoints / install marker) is gone
  [ ! -e "${SANDBOX_ROOT}/vufind/local/docker" ]

  assert_snapshot reset-data
}

@test "reset-data: wrong confirmation → nothing is deleted" {
  docker_sh_input "nope" reset-data
  assert_failure
  assert_output_contains "DANGER ZONE"
  [ -f "${SANDBOX_ROOT}/Docker/volume/postgres/sample.dat" ]
  [ -d "${SANDBOX_ROOT}/lareferencia-core-lib" ]
  refute_called "down"
}

@test "reset-data: typing RESET confirms" {
  docker_sh_input "RESET" reset-data
  assert_success
  [ ! -f "${SANDBOX_ROOT}/Docker/volume/postgres/sample.dat" ]
}

@test "reset-data: lists exactly the directories that will be deleted" {
  docker_sh_input "nope" reset-data
  local dir
  for dir in Docker/data Docker/volume/postgres Docker/volume/solr Docker/volume/elasticsearch \
             Docker/volume/lareferencia Docker/volume/vufind Docker/volume/vufind-db \
             vufind/local/docker; do
    assert_output_contains "- ${dir}"
  done
}

@test "reset-data: a module with uncommitted changes or unpushed commits is kept" {
  local m="${SANDBOX_ROOT}/lareferencia-core-lib" c="${SANDBOX_ROOT}/lareferencia-shell"
  rm -rf "${m}/.git" "${c}/.git"
  "${REAL_GIT}" -C "${m}" init -q && "${REAL_GIT}" -C "${m}" add -A \
    && "${REAL_GIT}" -C "${m}" -c user.name=t -c user.email=t@example.org commit -q -m local
  echo "edited" >> "${m}/pom.xml"                       # uncommitted change
  "${REAL_GIT}" -C "${c}" init -q && "${REAL_GIT}" -C "${c}" add -A \
    && "${REAL_GIT}" -C "${c}" -c user.name=t -c user.email=t@example.org commit -q -m local   # never pushed
  docker_sh reset-data --yes
  assert_success
  assert_output_contains "Kept modules with local work"
  [ -d "${m}" ] && [ -d "${c}" ]
  [ ! -d "${SANDBOX_ROOT}/lareferencia-entity-lib" ]
}
