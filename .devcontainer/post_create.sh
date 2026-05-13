#!/usr/bin/env sh
# Copyright (c) 2026 LeafLabs, LLC
# SPDX-License-Identifier: MIT
set -eu

# Workspace directory starts off owned by root
sudo chown "$(id -un)":"$(id -gn)" ../

# Initialize and update west workspace
west init -l .
cd ..
west update
