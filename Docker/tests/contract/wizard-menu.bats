#!/usr/bin/env bats
# Wizard navigation: grouped submenus, Esc never changes anything, and
# destructive actions need an explicit confirmation.

load ../helpers/sandbox

setup_file() { sandbox::build_template; }
setup()      { sandbox::create; }

@test "wizard settings submenu: toggles the build cache" {
  docker_sh modules on elastic   # creates Docker/.env
  wizard "⚙️" "🏗"
  [ "$(env_get DOCKER_BUILD_CACHE)" = "off" ]
  grep -q "choose: 🏗️ Build Cache: \[On\]" "${GUM_LOG}"
}

@test "wizard modules: Esc keeps the enabled modules" {
  docker_sh modules on elastic
  wizard "📦"
  [ "$(env_get DEV_MODULE_ELASTIC)" = "on" ]
  assert_output_contains "Modules unchanged."
}

@test "wizard teardown: answering no removes nothing" {
  wizard "🧰" "🧹" no
  grep -q "confirm: Remove all containers" "${GUM_LOG}"
  ! grep -q " down" "${FAKE_LOG}"
}

@test "wizard reset data: without typing the project name nothing is deleted" {
  wizard "🧰" "💣"
  assert_output_contains "Reset cancelled: nothing was deleted."
  ! grep -q " rm " "${FAKE_LOG}"
}

@test "wizard data submenu: users entry is visible with the harvester stopped" {
  wizard "🗄️" "👥"
  grep -q "choose: 👥 Manage Harvester Users (requires the harvester running)" "${GUM_LOG}"
  assert_output_contains "Start the platform with the harvester module first"
}
