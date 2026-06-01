FROM debian:trixie-slim AS base_installer

ARG ARM_NONE_EABI_PATH=/opt/gcc-arm-none-eabi
ARG ARM_NONE_EABI_TARBALL=arm-gnu-toolchain-15.2.rel1-x86_64-arm-none-eabi.tar.xz
ARG ARM_TARBALL_URL="https://developer.arm.com/-/media/Files/downloads/gnu/15.2.rel1/binrel/arm-gnu-toolchain-15.2.rel1-x86_64-arm-none-eabi.tar.xz"

# set the toolchain path
ARG USER_PATH="${PATH}:${ARM_NONE_EABI_PATH}/bin:/opt/pclp:/usr/local/rust/bin"

# base image has python 3.12
ARG PYTHON_VERSION="3.13"

# GoogleTest
# release-v1.17.0
ARG GTEST_HASH=52eb810
ARG GTEST_PARALLEL_HASH=cd488bd
ARG FUZZTEST_HASH=b73724d
# GCC version
ARG GCC_VER=14

# Defaults for base image
ARG DKR_USER_UID=1000
ARG DKR_USER_GID=${DKR_USER_UID}
# default user
ARG DKR_USER_NAME=rabbit

ENV RUSTUP_HOME=/usr/local/rust
ENV CARGO_HOME=/usr/local/rust


WORKDIR /
# arm toolchain
# PRECOMMIT comment out next statement
#COPY docker-data/${ARM_NONE_EABI_TARBALL} ./
COPY docker-data/.bashrc /etc/bash.bashrc
# Python packages
COPY docker-data/requirements.txt ./
# pc-lint
COPY docker-data/pclint/ /opt/
# shellcheck
COPY docker-data/shellcheck-v0.11.0/shellcheck /usr/bin/

RUN DEBIAN_FRONTEND=noninteractive \
    apt -y update \
    && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    ccze \
    colorized-logs \
    cppcheck \
    curl \
    doctest \
    doctest-dev \
    doxygen \
    # gcc
    gcc-${GCC_VER} \
    g++-${GCC_VER} \
    gdb \
    git \
    gnupg2 \
    gpg-agent \
    graphviz \
    jq \
    lcov \
    libglib2.0-dev \
    libusb-1.0 \
    libusb-1.0-0 \
    libusb-dev \
    ninja-build \
    nlohmann-json3-dev \
    openocd \
    parallel \
    pkg-config \
    python${PYTHON_VERSION} \
    python3-pip \
    shfmt \
    ssh \
    stlink-tools \
    tar \
    udev \
    usbutils \
    wget \
    xvfb \
    xz-utils \
    zip  \
    && echo "export PATH=${USER_PATH}" >> /etc/bash.bashrc \
     # Do not use dash, make /bin/sh symlink to bash instead of dash:
    && echo "dash dash/sh boolean false" | debconf-set-selections \
    && DEBIAN_FRONTEND=noninteractive dpkg-reconfigure dash \
    # Add a new user with specified UID and GID
    && groupadd --gid ${DKR_USER_GID} ${DKR_USER_NAME} \
    && useradd --uid ${DKR_USER_UID} --gid ${DKR_USER_GID} --shell /bin/bash ${DKR_USER_NAME} \
    # add an .ssh directory for the keys
    && mkdir -p /home/${DKR_USER_NAME}/.ssh \
    && chown -R ${DKR_USER_UID}:${DKR_USER_GID} /home/${DKR_USER_NAME} \
    # add the user to the dialout group
    && usermod -a -G dialout ${DKR_USER_NAME} \
    && usermod -a -G tty ${DKR_USER_NAME} \
    # make python latest version the default
    && ln -sf /usr/bin/python${PYTHON_VERSION} /usr/bin/python \
    && PIP_BREAK_SYSTEM_PACKAGES=1 pip install --no-cache-dir --no-input -r requirements.txt \
    # set to the latest versions of the toolchain
    && update-alternatives --install /usr/bin/gcc gcc /usr/bin/gcc-${GCC_VER} 60 \
        --slave /usr/bin/g++ g++ /usr/bin/g++-${GCC_VER}     \
        --slave /usr/bin/gcov gcov /usr/bin/gcov-${GCC_VER} \
    # install rustup
    && curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path \
    # clear out the cache
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/tmp/* /requirements.txt \
    && chmod a+rx /etc/bash.bashrc \
    # install the arm toolchain
    # PRECOMMIT uncomment next statement
    && wget ${ARM_TARBALL_URL} \
    && mkdir -p ${ARM_NONE_EABI_PATH} \
    && tar -xf ${ARM_NONE_EABI_TARBALL} --strip-components=1 -C ${ARM_NONE_EABI_PATH} \
    && rm -rf ${ARM_NONE_EABI_TARBALL} \
    # /opt and /tmp writable by anyone
    && chmod a+rw /opt /tmp


WORKDIR /opt/
USER ${DKR_USER_NAME}
# install googletest
RUN git clone https://github.com/google/googletest.git \
    && cd googletest \
    && git reset --hard ${GTEST_HASH} \
# Install GoogleTest Parallel
##############################
# Latest main as of July 2025 (no version, release or tags available)
    && cd /opt/ \
    && git clone https://github.com/google/gtest-parallel.git \
    && cd gtest-parallel \
    && git reset --hard ${GTEST_PARALLEL_HASH} \
# Install Google fuzztest
    && cd /opt/ \
    && git clone https://github.com/google/fuzztest.git \
    && cd fuzztest \
    && git reset --hard ${FUZZTEST_HASH}

# allow anyone to write to the pclint directory to add in a license file
USER root
RUN git config --global --add safe.directory /opt/googletest \
&& git config --global --add safe.directory /opt/gtest-parallel \
&& chmod -R a+rw /opt/pclp

USER ${DKR_USER_NAME}
WORKDIR /workspace
SHELL ["/usr/bin/bash", "-c"]
ENV RUSTUP_HOME=/usr/local/rust
ENV CARGO_HOME=/usr/local/rust
ENV PATH="${USER_PATH}"
ENV CLICOLOR=1
ENV CLICOLOR_FORCE=1
CMD ["source /etc/bash.bashrc"]

