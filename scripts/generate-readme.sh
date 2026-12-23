#!/usr/bin/env bash
# Exit on error
set -euo pipefail

IMAGE="${1:-}"
if [[ -f .env ]]; then
  # shellcheck source=/dev/null
  source .env
fi
IMAGE="${IMAGE:-${RESULT_IMAGE:-arm32_fw_tchain:latest}}"
readme_file="README.md"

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
  printf "%-16s | " "${name}" >> "${readme_file}"
  #shellcheck disable=SC2310
  if output=$(run_in_image "${cmd}" 2>/dev/null); then
    if [[ -n "${output//[$'\t\n\r ']}" ]]; then
      echo "${output//$'\n'/\n                }"
      echo "${output//$'\n'/\n                }" >> "${readme_file}"
    else
      echo "n/a"
      echo "n/a" >> "${readme_file}"
    fi
  else
    echo "missing"
    echo "missing" >> "${readme_file}"
  fi
}

fetch_python_pkg() {
  local name="$1"
  local module="$2"
  fetch "${name}" "python -c 'import importlib, sys; m=importlib.import_module(\"${module}\"); print(getattr(m, \"__version__\", getattr(m, \"VERSION\", \"unknown\")))'"
}

get_app_versions(){
  printf "Checking versions in Docker image: %s\n\n" "${IMAGE}"
  
  fetch "arm-none-eabi-gcc" "/opt/gcc-arm-none-eabi/bin/arm-none-eabi-gcc --version | head -n1 | sed -E 's/.* ([0-9]+(\.[0-9]+)+) .*/\1/'"
  fetch "build-essential" "dpkg -s build-essential 2>/dev/null | awk -F': ' '/^Version:/{print \$2}'"
  fetch "ccze" "ccze --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "clang-format" "command -v clang-format >/dev/null && clang-format --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "cmake" "cmake --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "convco" "convco --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "curl" "curl --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "doctest" "doctest --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "flawfinder" "flawfinder --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "gcovr" "gcovr --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "git" "git --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "graphviz" "dot -V 2>&1 | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "GoogleTest" "[[ -f /opt/googletest/CMakeLists.txt ]] && sed -nE 's/^set\\(GOOGLETEST_VERSION[[:space:]]+([^[:space:])]+)\\).*/\\1/p' /opt/googletest/CMakeLists.txt | head -n1 || echo 'missing'"
  fetch "lcov" "lcov --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "lizard" "lizard --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "ninja" "ninja --version | head -n1 | grep -oE '^[0-9]+([.][0-9]+)+'"
  fetch_python_pkg "numpy" "numpy"
  fetch_python_pkg "openpyxl" "openpyxl"
  fetch "PC-Lint" "[[ -f /opt/pclp/README ]] && grep 'Version' /opt/pclp/README | head -n1 | sed -E 's/.*Version ([0-9]+[^ ]*( [^ ]*)?).*$/\1/' || echo 'missing'"
  fetch "pytest" "pytest --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch_python_pkg "PyYAML" "yaml"
  fetch_python_pkg "regex" "regex"
  fetch_python_pkg "requests" "requests"
  fetch "rumdl" "rumdl --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "shellcheck" "shellcheck --version 2>/dev/null | awk -F': ' '/^version:/{print \$2}'"
  fetch "shfmt" "shfmt --version | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "ssh" "ssh -V 2>&1 | sed -nE 's/^OpenSSH_([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/p'"
  fetch "tar" "tar --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "uv" "uv --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "wget" "wget --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  fetch "zip" "zip --version 2>/dev/null | grep 'This is Zip' | sed -E 's/.*Zip ([0-9]+([.][0-9A-Za-z_-]+)*).*$/\1/'"
  
  
  printf "\nNote: some package versions are obtained from command output, others from Python package metadata.\n"
}

generate_readme()
{
  {
    printf "# Docker Image with GNU ARM None EABI toolchain\n\n"
    printf "## Using the Docker Hub image\n\n" 
    printf "\`\`\`shell\n"
    printf "docker pull %s:%s\n" "${HUB_TAG}" "${VERSION_TAG}" 
    printf "\`\`\`\n\n"
    printf "## Docker Image applications\n\n"
    printf "**Applications** | **Version**\n"
    printf "%s | %s\n" "--" "--"

  } > "${readme_file}"
  # version table
  get_app_versions

 {
    printf "## Building on local host\n\n"
    printf "Requirements for local builds are **Docker Engine** and **Docker Compose**\n\n"
    printf "To Build and test\n\n"
    printf "\`./ci/test\`\n\n"
    printf "Build only\n\n"
    printf "\`./scripts/build-docker-image.sh\`\n\n"
    printf "### PC Lint\n\n"
    printf "For PC-Lint you need a valid license to include it in your image\n\n"
    printf "\`Dockerfile-pclint\` file example:\n\n"
    printf "\`\`\`text\n"
    printf "FROM %s:%s\n\n"  "${HUB_TAG}" "${VERSION_TAG}"
    printf "COPY ./your-license-file.lic /opt/pclp/\n"
    printf "\`\`\`\n\n"
    printf "## Running a container\n\n"
    printf "\`\`\`shell\n"
    printf "docker run "
	  printf " --rm"
	  printf " --tty"
	  printf " --interactive"
	  printf " --env TERM=xterm-256color"
	  printf " --env HOST_UID=\$(id -u)"
	  printf " --env HOST_GID=\$(id -g)"
	  printf " --volume ./:/workspace/"
	  printf " ${RESULT_IMAGE:?}" # name of the image to use
	  printf " /bin/bash\n"  
    printf "\`\`\`\n\n"

  } >> "${readme_file}"  
}
main(){
  generate_readme
}
main "$@"