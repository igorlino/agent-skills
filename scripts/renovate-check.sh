#!/usr/bin/env bash
# Dry run of Renovate on this repository, with the Renovate release pinned here.
# The script, what it needs and its exit codes are in the upstream-release-assistant skill.
# Usage: scripts/renovate-check.sh
set -euo pipefail

# renovate: datasource=npm depName=renovate
RENOVATE_VERSION="45.49.9" # the Renovate release the dry run installs

cd "$(dirname "$0")/.."
exec bash skills/upstream-release-assistant/scripts/renovate-check.sh "$RENOVATE_VERSION"
