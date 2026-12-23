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

info "generate user id file"
run scripts/generate-user-ids.sh
# shellcheck source=/dev/null
source .user-ids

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

bld_cmd+=" --build-arg GCC_VER=${DKR_GCC_VERSION:?}"

bld_cmd+=" --build-arg SHELLCHECK_VERSION=${DKR_SHELLCHECK_VERSION:?}"
bld_cmd+=" --build-arg SHELLCHECK_TARBALL=${DKR_SHELLCHECK_TARBALL:?}"
bld_cmd+=" --build-arg SHELLCHECK_URL=${DKR_SHELLCHECK_URL:?}"

bld_cmd+=" --build-arg RUMDL_VERSION=${DKR_RUMDL_VERSION:?}"
bld_cmd+=" --build-arg RUMDL_TAR_GZ=${DKR_RUMDL_TAR_GZ:?}"
bld_cmd+=" --build-arg RUMDL_URL=${DKR_RUMDL_URL:?}"

bld_cmd+=" --build-arg PYTHON_VERSION=${DKR_PYTHON_VERSION:?}"

bld_cmd+=" --build-arg DKR_CONVCO_VERSION=${DKR_CONVCO_VERSION:?}"
bld_cmd+=" --build-arg DKR_CONVCO_TARGET=${DKR_CONVCO_TARGET:?}"
bld_cmd+=" --build-arg DKR_CONVCO_TAR_GZ=${DKR_CONVCO_TAR_GZ:?}"
bld_cmd+=" --build-arg DKR_CONVCO_URL=${DKR_CONVCO_URL:?}"

bld_cmd+=" --build-arg DKR_USER_NAME=${DKR_USER_NAME}"

# For local/private builds
#bld_cmd+=" --build-arg DKR_USER_UID=${HOST_UID}"
#bld_cmd+=" --build-arg DKR_USER_GID=${HOST_GID}"

# For Docker Hub images use default values
bld_cmd+=" --build-arg DKR_USER_UID=1000"
bld_cmd+=" --build-arg DKR_USER_GID=1000"

bld_cmd+=" -t ${RESULT_IMAGE:?}"
# build context
bld_cmd+=" ."

#echo "${bld_cmd}"
eval "${bld_cmd}"

