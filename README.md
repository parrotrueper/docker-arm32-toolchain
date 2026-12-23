# Docker Image with GNU ARM None EABI toolchain

## Using the Docker Hub image

```shell
docker pull parrotrueper/arm32_fw_tchain:1.3.0
```

## Docker Image applications

**Applications** | **Version**
-- | --
arm-none-eabi-gcc | 16.2.1
build-essential  | 12.12
ccze             | 0.2.1
clang-format     | 23.1.8
cmake            | 4.5.1
convco           | 0.7.2
curl             | 8.14.1
doctest          | 0.22.6
flawfinder       | 2.0.20
gcovr            | 8.9
git              | 2.47.3
graphviz         | 1
GoogleTest       | 1.18.0
lcov             | 2.0-1
lizard           | 1.26.1
ninja            | 1.13.2
numpy            | 2.5.5
openpyxl         | 3.1.5
PC-Lint          | 2025 SP1
pytest           | 9.2.0
PyYAML           | 6.0.5
regex            | 2026.12.10
requests         | 2.34.2
rumdl            | 0.4.2
shellcheck       | 0.12.0
shfmt            | 3.8.0
ssh              | 10.0p2
tar              | 1.35
uv               | 0.14.0
wget             | 1.25.0
zip              | 3.0
## Building on local host

Requirements for local builds are **Docker Engine** and **Docker Compose**

To Build and test

`./ci/test`

Build only

`./scripts/build-docker-image.sh`

### PC Lint

For PC-Lint you need a valid license to include it in your image

`Dockerfile-pclint` file example:

```text
FROM parrotrueper/arm32_fw_tchain:1.3.0

COPY ./your-license-file.lic /opt/pclp/
```

## Running a container

```shell
docker run  --rm --tty --interactive --env TERM=xterm-256color --env HOST_UID=$(id -u) --env HOST_GID=$(id -g) --volume ./:/workspace/ arm32_fw_tchain:latest /bin/bash
```

