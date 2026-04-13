# Docker Container with GNU ARM None EABI toolchain

image name `parrotrueper/arm32_fw_tchain:v1`

Contains arm GNU toolchain none eabi version 15.2

## Using the Docker Hub image

```shell
docker pull parrotrueper/arm32_fw_tchain:v1
```

## Docker Image applications

| **Applications** | **Version** | **Notes** |
| :--- | :---: | :--- |
| GoogleTest | 1.17.0 | TDD |
| Gtest-parallel | cd488bd | TDD |
| clang-format | 21.1.2 | lint |
| cmake | 4.3.1 | build |
| cpplint | 2.0.2 | lint |
| cppcheck | 2.17.1 | lint |
| flawfinder | 2.0.19 | lint |
| gcovr | 8.6 | test coverage |
| lizard | 1.21.3 | cyclomatic complexity |
| ninja | 1.12.4 | build |
| numpy | 2.4.4 | cmake dependency |
| paho-mqtt | 2.1.0 | mqtt dependency |
| pytest | 9.0.2 | TDD |
| pytest-mqtt | 0.7.0 | TDD |
| pyYAML | 6.0.3 | PC-lint dependency |
| regex | 2026.3.32 | PC-lint dependency |
| requests | 2.33.1 | firmware version number increment |
| openocd | 0.12.0 | debugging |
| openpyxl | 3.1.5 | PC-lint dependency |
| | | |
| build-essential | | |
| ccze | | |
| curl | | |
| doctest | | |
| doctest-dev | | |
| doxygen | | |
| git-all | | |
| libglib2.0-dev | | |
| graphviz | | Doxygen dependency |
| lcov | | Doxygen dependency |
| ninja-build | | Doxygen dependency |
| nlohmann-json3-dev | | Doxygen dependency |
| parallel | | |
| shellcheck | 0.11.0 | linter |
| shfmt | 3.8.0 | shell formatter |
| ssh | OpenSSH_10.0p2 | |
| st-util | 1.8.0 | gdb server for st |
| tar | 1.35 | |
| wget | 1.25.0 | |
| xvfb | | |
| zip | | |
| PC-Lint | 2025-03-31 SP1 | requires valid license |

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
