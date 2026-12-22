FROM debian:trixie-slim AS base_installer

ARG ARM_NONE_EABI_PATH=/opt/gcc-arm-none-eabi
ARG ARM_NONE_EABI_TARBALL=arm-gnu-toolchain-15.3.rel1-x86_64-arm-none-eabi.tar.xz
ARG ARM_TARBALL_URL="https://gitlab.arm.com/api/v4/projects/tooling%2Fgnu-toolchains-for-arm/packages/generic/gnu-toolchain/15.3.rel1/arm-gnu-toolchain-15.3.rel1-x86_64-arm-none-eabi.tar.xz"

# set the toolchain path
ARG USER_PATH="${PATH}:${ARM_NONE_EABI_PATH}/bin:/opt/pclp"

# base image has python 3.12
ARG PYTHON_VERSION="3.14"

# GoogleTest
# release-v1.17.0
ARG GTEST_HASH=52eb810

# GCC version
ARG GCC_VER=14

# shell linter
ARG SHELLCHECK_VERSION="0.12.0"
ARG SHELLCHECK_TARBALL="shellcheck-v${SHELLCHECK_VERSION}.linux.x86_64.tar.xz"
ARG SHELLCHECK_URL="https://github.com/koalaman/shellcheck/releases/download/v${SHELLCHECK_VERSION}/${SHELLCHECK_TARBALL}"

# markdown linter
ARG RUMDL_VERSION="v0.4.2"
ARG RUMDL_TAR_GZ="rumdl-${RUMDL_VERSION}-x86_64-unknown-linux-gnu.tar.gz"
ARG RUMDL_URL="https://github.com/rvben/rumdl/releases/download/${RUMDL_VERSION}/${RUMDL_TAR_GZ}"

# conventional commit CLI
ARG DKR_CONVCO_VERSION="v0.7.2"
ARG DKR_CONVCO_TARGET="x86_64-unknown-linux-musl"
ARG DKR_CONVCO_TAR_GZ="convco-${DKR_CONVCO_VERSION}-${DKR_CONVCO_TARGET}.tar.gz"
ARG DKR_CONVCO_URL="https://github.com/convco/convco/releases/download/${DKR_CONVCO_VERSION}/${DKR_CONVCO_TAR_GZ}"

# Defaults for base image
ARG DKR_USER_UID=1000
ARG DKR_USER_GID=1000
# default user
ARG DKR_USER_NAME=rabbit

WORKDIR /
# arm toolchain
# PRECOMMIT comment out next statement
#COPY docker-data/${ARM_NONE_EABI_TARBALL} ./
COPY docker-data/.bashrc /etc/bash.bashrc
# Python packages
COPY docker-data/requirements.txt ./
# pc-lint
COPY docker-data/pclint/ /opt/
# entrypoint script
COPY docker-data/entrypoint.sh /usr/local/bin/entrypoint.sh

COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

RUN DEBIAN_FRONTEND=noninteractive \
    apt -y update \
    && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    ccze \
    colorized-logs \
    curl \
    doctest \
    doctest-dev \
    # gcc
    gcc-${GCC_VER} \
    g++-${GCC_VER} \
    gdb \
    git \
    gnupg2 \
    gpg-agent \
    gosu \
    jq \
    lcov \
    pkg-config \
    python${PYTHON_VERSION} \
    shfmt \
    ssh \
    tar \
    udev \
    usbutils \
    wget \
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
    && uv pip install --system --break-system-packages -r requirements.txt \
    # set to the latest versions of the toolchain
    && update-alternatives --install /usr/bin/gcc gcc /usr/bin/gcc-${GCC_VER} 60 \
        --slave /usr/bin/g++ g++ /usr/bin/g++-${GCC_VER}     \
        --slave /usr/bin/gcov gcov /usr/bin/gcov-${GCC_VER} \
    # clear out the cache
    && apt-get clean \
    # install shellcheck
    && cd /tmp \
    && wget ${SHELLCHECK_URL} \
    && tar -xf ${SHELLCHECK_TARBALL} \
    && mv shellcheck-v${SHELLCHECK_VERSION}/shellcheck /usr/bin/ \
    # install rumdl
    && cd /tmp \
    && wget ${RUMDL_URL} \
    && tar -xzf ${RUMDL_TAR_GZ} \
    && mv rumdl /usr/bin/ \
    # install convco
    && cd /tmp \
    && wget ${DKR_CONVCO_URL} \
    && tar -xzf ${DKR_CONVCO_TAR_GZ} --strip-components=1 "convco-${DKR_CONVCO_VERSION}-${DKR_CONVCO_TARGET}/convco" \
    && install -m 755 convco /usr/local/bin/convco \
    && cd / \
    && rm -rf /var/lib/apt/lists/* /var/tmp/* /requirements.txt \
    && chmod a+rx /etc/bash.bashrc \
    # install the arm toolchain
    # PRECOMMIT uncomment next statement
    && wget ${ARM_TARBALL_URL} \
    && mkdir -p ${ARM_NONE_EABI_PATH} \
    && tar -xf ${ARM_NONE_EABI_TARBALL} --strip-components=1 -C ${ARM_NONE_EABI_PATH} \
    && rm -rf ${ARM_NONE_EABI_TARBALL} \
    && rm -rf /opt/gcc-arm-none-eabi/share/doc \
    && rm -rf /opt/gcc-arm-none-eabi/share/info \
    && rm -rf /opt/gcc-arm-none-eabi/share/man \
    && rm -rf /usr/share/doc/* /usr/share/man/* /usr/share/info/* \
    && rm -rf /tmp/* \
    # /opt and /tmp writable by anyone
    && chmod a+rw /opt /tmp \
    && chmod +x /usr/local/bin/entrypoint.sh


WORKDIR /opt/
USER ${DKR_USER_NAME}
# install googletest
RUN git clone https://github.com/google/googletest.git \
    && cd googletest \
    && git reset --hard ${GTEST_HASH} \
    && rm -rf .git

# allow anyone to write to the pclint directory to add in a license file
USER root
RUN git config --global --add safe.directory /opt/googletest \
&& chmod -R a+rw /opt/pclp

#USER ${DKR_USER_NAME}
WORKDIR /workspace
SHELL ["/usr/bin/bash", "-c"]
ENV PATH="${USER_PATH}"
ENV DKR_USER_NAME=${DKR_USER_NAME}
ENV HOME="/home/${DKR_USER_NAME}"
ENV CLICOLOR=1
ENV CLICOLOR_FORCE=1
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/usr/bin/bash"]
