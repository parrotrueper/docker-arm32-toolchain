#!/usr/bin/env bash
# Exit on error
set -euo pipefail

# shellcheck source=/dev/null
. ci/functions.sh

# Default files
input_file=".env"
output_file="docker-data/requirements.txt"

# Clear the requirements.txt file
run rm -rf "${output_file}"

# Scan for lines containing "#<_DKR_PY_REQ_>" and add the entry to a
# requirements file
grep '#<_DKR_PY_REQ_>' "${input_file}" | sed 's/^# *<_DKR_PY_REQ_> *//' >>"${output_file}"

info "Generated ${output_file}"
run cat "${output_file}"
