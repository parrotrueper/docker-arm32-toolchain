# Docker Container with GNU ARM None EABI toolchain

## Using the Docker Hub image

```shell
docker pull parrotrueper/arm32_fw_tchain:1.1.2
```

## Docker Image applications

**Applications**      | **Version**
---                   | ---
==arm-none-eabi-gcc== | ==15.3.1==
build-essential       | 12.12
ccze                  | 0.2.1
clang-format          | 22.1.2
cmake                 | 4.3.1
cpplint               | 2.0.2
cppcheck              | 2.17.1
curl                  | 8.14.1
doctest               | 0.22.6
doxygen               | 1.9.8
flawfinder            | 2.0.19
gcovr                 | 8.6
git                   | 2.47.3
graphviz              | 2.42.4
FuzzTest              | b73724d
GoogleTest            | 52eb8108
Gtest-parallel        | cd488bd
lcov                  | 2.0-1
lizard                | 1.21.3
mdl                   | 0.13.0
ninja                 | 1.12.1
nlohmann-json         | 3.11.3
numpy                 | 2.4.4
openocd               | 0.12.0
openpyxl              | 3.1.5
paho-mqtt             | 2.1.0
parralel              | 20240222
PC-Lint               | 2025 SP1
pytest                | 9.0.2
pytest-mqtt           | 0.7.0
PyYAML                | 6.0.3
regex                 | 2026.3.32
requests              | 2.33.1
shellcheck            | 0.11.0
shfmt                 | 3.8.0
ssh                   | 10.0p2
st-util               | 1.8.0
tar                   | 1.35
wget                  | 1.25.0
zip                   | 3.0

## Building on local host

Requirements for local builds are **Docker Engine** and **Docker Compose**

To Build and test

`./ci/test`

Build only

`./scripts/build-docker-image.sh`

### PC Lint

For PC-Lint you need a valid license to include it in your image

Dockerfile-pclint

```shell
FROM parrotrueper/arm32_fw_tchain:latest

COPY ./your-license-file.lic /opt/pclp/
```
