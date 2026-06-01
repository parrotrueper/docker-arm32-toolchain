#!/usr/bin/env bash
# Exit on error
set -euo pipefail

IMAGE="${1:-}"
if [[ -f .env ]]; then
  # shellcheck source=/dev/null
  source .env
fi
IMAGE="${IMAGE:-${RESULT_IMAGE:-arm32_fw_tchain:latest}}"

usage() {
  cat <<EOF
Usage: $0 [docker-image]

Query versions for the applications listed in README.md from a built Docker image.
If no image is provided, the script uses ".env" RESULT_IMAGE or defaults to arm32_fw_tchain:latest.
EOF
}

if [[ "${IMAGE:-}" == "" || "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
  usage
  exit 0
fi

if ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then
  echo "ERROR: Docker image '${IMAGE}' not found locally." >&2
  echo "Build the image first or pass a valid image tag." >&2
  exit 1
fi

run_in_image() {
  docker run --rm "${IMAGE}" bash -lc "$*"
}

fetch() {
  local name="$1"
  local cmd="$2"
  printf "%-16s : " "${name}"
  #shellcheck disable=SC2310
  if output=$(run_in_image "${cmd}" 2>/dev/null); then
    if [[ -n "${output//[$'\t\n\r ']}" ]]; then
      echo "${output//$'\n'/\n                }"
    else
      echo "n/a"
    fi
  else
    echo "missing"
  fi
}

fetch_python_pkg() {
  local name="$1"
  local module="$2"
  fetch "${name}" "python -c 'import importlib, sys; m=importlib.import_module(\"${module}\"); print(getattr(m, \"__version__\", getattr(m, \"VERSION\", \"unknown\")))'"
}

printf "Checking versions in Docker image: %s\n\n" "${IMAGE}"

fetch "arm-none-eabi-gcc" "/opt/gcc-arm-none-eabi/bin/arm-none-eabi-gcc --version | head -n1 | sed -E 's/.* ([0-9]+(\.[0-9]+)+) .*/\1/'"
fetch "build-essential" "dpkg -s build-essential 2>/dev/null | awk -F': ' '/^Version:/{print \$2}'"
fetch "cargo" "/usr/local/rust/bin/cargo --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "ccze" "ccze --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "clang-format" "command -v clang-format >/dev/null && clang-format --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "cmake" "cmake --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "cpplint" "python -m pip show cpplint 2>/dev/null | awk -F': ' '/^Version:/{print \$2}'"
fetch "cppcheck" "cppcheck --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "curl" "curl --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "doctest" "doctest --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "doxygen" "doxygen --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "flawfinder" "flawfinder --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "gcovr" "gcovr --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "git" "git --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "graphviz" "dot -V 2>&1 | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "FuzzTest" "[[ -d /opt/fuzztest ]] && cd /opt/fuzztest && git rev-parse --short HEAD || echo 'missing'"
fetch "GoogleTest" "[[ -d /opt/googletest ]] && cd /opt/googletest && git rev-parse --short HEAD || echo 'missing'"
fetch "Gtest-parallel" "[[ -d /opt/gtest-parallel ]] && cd /opt/gtest-parallel && git rev-parse --short HEAD || echo 'missing'"
fetch "lcov" "lcov --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "lizard" "lizard --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "ninja" "ninja --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "nlohmann-json" "grep 'version' /usr/include/nlohmann/json.hpp 2>/dev/null | head -n1 | sed -E 's/.*version ([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch_python_pkg "numpy" "numpy"
fetch "openocd" "openocd --version 2>&1 | head -n1 | sed -n 's/^Open On-Chip Debugger //p'"
fetch_python_pkg "openpyxl" "openpyxl"
fetch_python_pkg "paho-mqtt" "paho.mqtt"
fetch "parallel" "parallel --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "PC-Lint" "[[ -f /opt/pclp/README ]] && grep 'Version' /opt/pclp/README | head -n1 | sed -E 's/.*Version ([0-9]+[^ ]*( [^ ]*)?).*$/\1/' || echo 'missing'"
fetch "pytest" "pytest --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch_python_pkg "pytest-mqtt" "pytest_mqtt"
fetch_python_pkg "PyYAML" "yaml"
fetch_python_pkg "regex" "regex"
fetch_python_pkg "requests" "requests"
fetch "rust" "/usr/local/rust/bin/rustc --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "shellcheck" "shellcheck --version 2>/dev/null | awk -F': ' '/^version:/{print \$2}'"
fetch "shfmt" "shfmt --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "ssh" "ssh -V 2>&1 | sed -nE 's/^OpenSSH_([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/p'"
fetch "st-util" "st-util --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "tar" "tar --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "wget" "wget --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
fetch "zip" "zip --version 2>/dev/null | grep 'This is Zip' | sed -E 's/.*Zip ([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"


printf "\nNote: some package versions are obtained from command output, others from Python package metadata.\n"
