#!/usr/bin/env bash
# Exit on error
set -euo pipefail

#-------------------------------------------
# Run the test harness. Invoke as "ci/test".
#-------------------------------------------

# shellcheck source=/dev/null
. ci/functions.sh

# shellcheck source=/dev/null
source .env

info "generate python requirements file"
run scripts/generate-requirements.sh

info "generate compose files"
run scripts/generate-compose-files.sh

info "generate test environment file"
run scripts/generate-test-env.sh

bld_cmd="docker build"

if [[ "${VERBOSE:?}" == "yes" ]]; then
	bld_cmd+=" --progress=plain"
fi

if [[ "${USE_CACHE:?}" == "no" ]]; then
	bld_cmd+=" --no-cache"
fi
bld_cmd+=" --build-arg ARM_NONE_EABI_PATH=${DKR_ARM_NONE_EABI_PATH:?}"
bld_cmd+=" --build-arg ARM_NONE_EABI_TARBALL=${DKR_ARM_NONE_EABI_TARBALL:?}"
bld_cmd+=" --build-arg ARM_TARBALL_URL=${ARM_TARBALL_URL:?}"
bld_cmd+=" --build-arg GTEST_HASH=${DKR_GTEST_HASH:?}"
bld_cmd+=" --build-arg GTEST_PARALLEL_HASH=${DKR_GTEST_PARALLEL_HASH:?}"
bld_cmd+=" --build-arg FUZZTEST_HASH=${DKR_FUZZTEST_HASH:?}"
bld_cmd+=" --build-arg GCC_VER=${DKR_GCC_VERSION:?}"
bld_cmd+=" -t ${RESULT_IMAGE:?}"
# build context
bld_cmd+=" ."

#echo "${bld_cmd}"
eval "${bld_cmd}"

