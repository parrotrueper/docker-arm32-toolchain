#!/usr/bin/env bash
# Exit on error
set -euo pipefail

# shellcheck source=/dev/null
. ci/functions.sh
# shellcheck source=/dev/null
. .env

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

        GCC_VER: "${DKR_GCC_VERSION:?}"
        PYTHON_VERSION: "${DKR_PYTHON_VERSION:?}"
        GTEST_HASH: ${DKR_GTEST_HASH:?}
        GTEST_PARALLEL_HASH: ${DKR_GTEST_PARALLEL_HASH:?}
        FUZZTEST_HASH: ${DKR_FUZZTEST_HASH:?}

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
    user: rabbit

EOF
