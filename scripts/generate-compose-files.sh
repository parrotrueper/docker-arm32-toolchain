#!/usr/bin/env bash
# Exit on error
set -euo pipefail

# shellcheck source=/dev/null
. ci/functions.sh
# shellcheck source=/dev/null
. .env
# shellcheck source=/dev/null
. .user-ids

info "generating compose file for Docker HUB CI build"
ci_hub_file="docker-compose.test.yml"

cat <<EOF > "${ci_hub_file}"
# ATTENTION!
# Automatically generated file. Do not edit directly.
# Docker HUB CI build ignores the .env file, hence why everything here is hard
# coded.
services:
  sut:
    image: ${HUB_TAG:?}
    build:
      context: .
      args:
        ARM_NONE_EABI_PATH: "${DKR_ARM_NONE_EABI_PATH:?}"
        ARM_NONE_EABI_TARBALL: "${DKR_ARM_NONE_EABI_TARBALL:?}"
        ARM_TARBALL_URL: "${ARM_TARBALL_URL:?}"
        GTEST_HASH: "${DKR_GTEST_HASH:?}"
        GCC_VER: "${DKR_GCC_VERSION:?}"
        SHELLCHECK_VERSION: "${DKR_SHELLCHECK_VERSION:?}"
        SHELLCHECK_TARBALL: "${DKR_SHELLCHECK_TARBALL:?}"
        SHELLCHECK_URL: "${DKR_SHELLCHECK_URL:?}"
        RUMDL_VERSION: "${DKR_RUMDL_VERSION:?}"
        RUMDL_TAR_GZ: "${DKR_RUMDL_TAR_GZ:?}"
        RUMDL_URL: "${DKR_RUMDL_URL:?}"
        PYTHON_VERSION: "${DKR_PYTHON_VERSION:?}"
        DKR_USER_UID: "${HOST_UID:?}"
        DKR_USER_GID: "${HOST_GID:?}"
    environment:
      HOST_UID: "${HOST_UID:?}"
      HOST_GID: "${HOST_GID:?}"

    volumes:
      - ./:/workspace/
    working_dir: /workspace/
    command: /usr/bin/bash ./unit-tests/run-tests.sh
    user: root

EOF

compose_test_file="docker-compose.override.yml"
info "Generating compose file for local unit tests: ${compose_test_file}"

cat <<EOF > "${compose_test_file}"
services:
  sut:
    user: ${DKR_USER_NAME}

EOF
