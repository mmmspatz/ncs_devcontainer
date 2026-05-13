# Copyright (c) 2026 LeafLabs, LLC
# SPDX-License-Identifier: MIT
#
FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    sudo \
    locales \
    git \
    ca-certificates \
    vim \
    curl \
    less \
    bash-completion \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Install J-Link (udev is required for post-installation script)
# J-Link is intentionally left on the rolling "latest" URL: SEGGER retires old
# versions, J-Link must stay compatible with DK onboard firmware (which
# auto-updates), and pinning an old .deb risks 404s on rebuild. Accept that
# image rebuilds may pick up a newer JLink — this is the SEGGER-blessed model.
RUN :\
    # Download J-Link .deb package with license acceptance
    && curl -L -d "accept_license_agreement=accepted" https://www.segger.com/downloads/jlink/JLink_Linux_x86_64.deb -o /tmp/JLink_Linux_x86_64.deb \
    && apt-get update \
    # Create temporary fake udevadm to satisfy postinst script
    && printf '#!/bin/sh\nexit 0\n' > /usr/bin/udevadm \
    && chmod +x /usr/bin/udevadm \
    # # Install J-Link package
    && apt-get install -y /tmp/JLink_Linux_x86_64.deb \
    # Clean up temporary files
    && rm -rf /tmp/JLink_Linux_x86_64.deb /usr/bin/udevadm \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Install nrfutil
ARG NRFUTIL_VERSION=8.2.0
ARG NRFUTIL_SHA256=fabe84198efe045a7cdcc9d5132669c1bc2cb168f61db93f2261ae4fd980e73f
RUN :\
    # Download nrfutil tarball
    && curl -L -o /tmp/nrfutil.tar.gz "https://files.nordicsemi.com/ui/api/v1/download?repoKey=swtools&path=external/nrfutil/packages/nrfutil/nrfutil-x86_64-unknown-linux-gnu-${NRFUTIL_VERSION}.tar.gz" \
    # Verify checksum
    && echo "${NRFUTIL_SHA256}  /tmp/nrfutil.tar.gz" | sha256sum -c - \
    # Extract and install to /usr/local
    && tar -xzf /tmp/nrfutil.tar.gz -C /tmp \
    && install -Dm755 "/tmp/nrfutil-x86_64-unknown-linux-gnu-${NRFUTIL_VERSION}/data/bin/nrfutil" /usr/local/bin/nrfutil \
    && install -Dm644 "/tmp/nrfutil-x86_64-unknown-linux-gnu-${NRFUTIL_VERSION}/data/share/nrfutil-core/licenses.json" /usr/local/share/licenses/nrfutil/licenses.json \
    # Clean up
    && rm -rf /tmp/nrfutil.tar.gz "/tmp/nrfutil-x86_64-unknown-linux-gnu-${NRFUTIL_VERSION}"


# ---------------------------------------------------------
# Create the default devcontainer user.
# VS Code will *automatically patch* UID/GID to match the host
# if "updateRemoteUserUID": true is set in devcontainer.json.
# ---------------------------------------------------------

# Set locale to en_US.UTF-8
RUN : \
    && sed -i 's/# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen en_US.UTF-8 \
    && update-locale LANG=en_US.UTF-8

ENV LANG en_US.UTF-8
ENV LANGUAGE en_US:en
ENV LC_ALL en_US.UTF-8

ARG USERNAME=user
ARG USER_UID=1000
ARG USER_GID=1000

RUN : \
    && groupadd --gid $USER_GID $USERNAME \
    && useradd --uid $USER_UID --gid $USER_GID -m $USERNAME --shell /bin/bash \
    && usermod -aG sudo $USERNAME \
    && echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/90-user


ARG NCS_VERSION=v3.3.0
ENV NCS_DIR=/opt/ncs
RUN : \
    && nrfutil install toolchain-manager \
    && nrfutil toolchain-manager install --ncs-version $NCS_VERSION --install-dir "$NCS_DIR" --skip-cmake-registration \
    && nrfutil toolchain-manager env --as-script --install-dir "$NCS_DIR" > "$NCS_DIR/toolchain-env.sh" \
    && rm -rf "$NCS_DIR/downloads"

# Insanity: SDK's bundled nrfutil writes logs to the install dir
RUN . "$NCS_DIR/toolchain-env.sh" && chmod -R o+w "$NRFUTIL_HOME/logs"

# Make the toolchain env apply to every shell, not just interactive logins.
# - BASH_ENV: sourced by bash when invoked non-interactively (covers
#   `docker exec <c> bash -c '...'`, which is how agents typically run tools).
# - /etc/profile.d/: sourced by login shells (VS Code terminals, ssh).
# - ~/.bashrc: sourced by interactive non-login bash (normal terminal).
# Together these cover interactive humans, login shells, and non-interactive
# bash invocations. Raw `sh -c` (dash) still won't pick it up — agents that
# need POSIX-sh semantics should explicitly `. /opt/ncs/toolchain-env.sh`.
ENV BASH_ENV=/opt/ncs/toolchain-env.sh
RUN ln -sf "$NCS_DIR/toolchain-env.sh" /etc/profile.d/ncs.sh

# Default user for VS Code
USER $USERNAME

RUN echo "source ${NCS_DIR}/toolchain-env.sh" >> ~/.bashrc
