#!/usr/bin/env bash
# Exit on error
set -euo pipefail

# shellcheck source=/dev/null
. ci/functions.sh

# shellcheck source=/dev/null
. unit-tests/.testenv

# shellcheck source=/dev/null
. .env

# shellcheck source=/dev/null
. unit-tests/linter/have-license.sh

info "Test toolchain versions"

info "Test ARM compiler in path"
run printenv PATH | grep "/opt/gcc-arm-none-eabi/bin"

info "Test gcc version match"
run gcc --version | grep "${DKR_GCC_VERSION:?}"

info "Test ARM compiler version match"
run arm-none-eabi-gcc --version | grep "${ARM_RELEASE_VERSION:?}"

info "Test for cmake"
run cmake --version

info "Test for ninja"
run ninja --version

info "Test for stlink tools"
run st-flash --version
run st-info --version
run st-trace --version
run st-util --version

info "Test for gdb"
run gdb --version

info "Test for openocd"
run openocd --version

info "Test for linter"
# check if PCLint is available, if not skip the test

# NOTE: PCLint requires a valid license file.
# check for a valid license file, skip the test if not found
# the license file is expected to be in /opt/pclp/pclp-subscription.lic
#shellcheck disable=SC2312
if [[ $(have_pclint_license) = "yes" ]]; then
    run pclp64_linux -version
else
    info "PCLint license file not found at /opt/pclint/pclp-subscription.lic"
    info "skipping PCLint version test"
fi

run cpplint --version
run cppcheck --version
run clang-format --version
run flawfinder --version

info "Test for lizard"
run lizard --version

info "Test for gcov"
run gcovr --version

info "Test shellcheck version match"
run shellcheck -V | grep "${SHELLCHECK_VERSION:?}"

info "Test python version match"
run python --version | grep "${DKR_PYTHON_VERSION:?}"

info "Doxygen"
run unit-tests/test-doxygen.sh

info "Test STM32 build"
info "Clean build dir ..."
run rm -rf ./unit-tests/blinky/build
run mkdir ./unit-tests/blinky/build

info "Build Blinky App"
run cmake -S ./unit-tests/blinky -B ./unit-tests/blinky/build --preset Release -G Ninja
run ninja -k 1 -C ./unit-tests/blinky/build

info "Test that .elf, .hex, .bin files are produced"
run ls -l ./unit-tests/blinky/build | grep "blinky.elf"
run ls -l ./unit-tests/blinky/build | grep "blinky.hex"
run ls -l ./unit-tests/blinky/build | grep "blinky.bin"

info "CMake + Ninja + PC Lint + Lizard + Coverage"
run rm -rf ./unit-tests/modules/template/test/build
run mkdir ./unit-tests/modules/template/test/build
run unit-tests/test-run-off-target-tests.sh -t template
run unit-tests/test-run-off-target-tests.sh -t common

info "gtest-parallel"
run /opt/gtest-parallel/gtest-parallel --help

info "Test for markdown linter"
run mdl --version

