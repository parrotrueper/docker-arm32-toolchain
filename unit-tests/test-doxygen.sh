#!/usr/bin/env bash
# Exit on error
set -e
set -u
set -o pipefail

# shellcheck source=/dev/null
. ci/functions.sh

# Doxygen environment variables
DOXYFILE_DIR="unit-tests/docs-config"
export DOXYGEN_INPUT="unit-tests/modules"
export DOXYGEN_OUT_DIR="unit-tests/documentation"
export DOXYGEN_PROJNAME="Docker Image Doxygen Unit Test"
export DOXYGEN_PROJBRIEF="Test image tools"

run mkdir -p "${DOXYGEN_OUT_DIR}"
run rm -rf "${DOXYFILE_DIR}/doxygen.log"
run doxygen ${DOXYFILE_DIR}/Doxyfile


# TODO: add doxysphynx tests, config here:
# https://boschglobal.github.io/doxysphinx/docs/getting_started.html
# https://jothepro.github.io/doxygen-awesome-css/
