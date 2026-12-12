#!/usr/bin/env bats
# Settings changed from the CLI end up in Docker/.env.

load ../helpers/sandbox

setup_file() { sandbox::build_template; }
setup()      { sandbox::create; }

@test "first run creates Docker/.env from .env.example" {
  [ ! -f "${SANDBOX_ROOT}/Docker/.env" ]
  docker_sh modules on elastic
  assert_success
  [ -f "${SANDBOX_ROOT}/Docker/.env" ]
}

@test "queries (ps, logs, modules status) never create or rewrite Docker/.env" {
  docker_sh modules status
  assert_success
  docker_sh ps
  assert_success
  [ ! -f "${SANDBOX_ROOT}/Docker/.env" ]

  env_set SERVICES_PORT_OFFSET 1000
  local before
  before="$(cat "${SANDBOX_ROOT}/Docker/.env")"
  docker_sh ps
  docker_sh logs harvester
  docker_sh modules status
  [ "$(cat "${SANDBOX_ROOT}/Docker/.env")" = "${before}" ]
  # ...but compose still gets the derived values (exported, not saved)
  assert_called "ps"
}

@test "setting a value already stored does not rewrite Docker/.env" {
  docker_sh modules on elastic
  touch -t 202001010000 "${SANDBOX_ROOT}/Docker/.env"
  docker_sh modules on elastic
  assert_success
  [ -z "$(find "${SANDBOX_ROOT}/Docker/.env" -newermt 2020-01-02)" ]
}

@test "modules on/off: changes the module state in .env" {
  docker_sh modules on elastic
  assert_success
  [ "$(env_get DEV_MODULE_ELASTIC)" = "on" ]

  docker_sh modules off elastic
  assert_success
  [ "$(env_get DEV_MODULE_ELASTIC)" = "off" ]
}

@test "modules on: an enabled module joins the next 'up'" {
  docker_sh modules on elastic
  docker_sh up
  assert_success
  assert_called "elasticsearch"
}

@test "modules on <unknown>: fails" {
  docker_sh modules on nope
  assert_failure
}

@test "modules status: lists every module and its services" {
  export FAKE_RUNNING="solr"
  docker_sh modules status
  assert_success
  local m
  for m in core solr harvester entity-rest shell vufind elastic watch oai; do
    assert_output_contains "${m}"
  done
  assert_output_contains "running"
}

@test "res <profile>: applies the resource profile" {
  docker_sh res low
  assert_success
  local key
  key="$(grep -m1 -oE '^[A-Z_]+' "${SANDBOX_ROOT}/Docker/profiles/low.env")"
  [ "$(env_get "${key}")" = "$(grep -m1 "^${key}=" "${SANDBOX_ROOT}/Docker/profiles/low.env" | cut -d= -f2-)" ]
}

@test "res: keys of the previous preset that the new one lacks are removed" {
  env_set LR_SOLR_HEAP 4g
  env_set LR_ELASTIC_HEAP 2g
  docker_sh res low
  assert_success
  [ "$(env_get LR_SOLR_HEAP)" = "512m" ]
  grep -v '^LR_SOLR_HEAP=' "${SANDBOX_ROOT}/Docker/profiles/low.env" > "${SANDBOX_ROOT}/Docker/profiles/low.env.new"
  mv "${SANDBOX_ROOT}/Docker/profiles/low.env.new" "${SANDBOX_ROOT}/Docker/profiles/low.env"
  docker_sh res low
  assert_success
  [ -z "$(env_get LR_SOLR_HEAP)" ]
}

@test "res: warns when a heap does not fit its container limit" {
  echo "LR_MEM_SOLR=1G" > "${SANDBOX_ROOT}/Docker/profiles/tiny.env"
  echo "LR_SOLR_HEAP=2g" >> "${SANDBOX_ROOT}/Docker/profiles/tiny.env"
  docker_sh res tiny
  assert_success
  assert_output_contains "Solr: heap 2g"
}

@test "every preset keeps the JVM heaps inside the memory limits" {
  local p
  for p in low medium high custom; do
    docker_sh res "${p}"
    assert_success
    refute_output_contains "does not fit"
  done
}
