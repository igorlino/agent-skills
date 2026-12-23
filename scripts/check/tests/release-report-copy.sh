#!/usr/bin/env bash
# The release-report workflow of this repository is the one the upstream-release-assistant
# skill ships, apart from its first comment, the path of the scripts and the version of an
# action, which an update can raise in one of the two first.
set -euo pipefail

cd "$(dirname "$0")/../../.."
skill=skills/upstream-release-assistant
plain() {
    sed -n '/^name:/,$p' "$1" | sed -E "s#$skill/scripts/#scripts/#; s/(uses: [^@]+)@.*/\1/"
}
if ! diff <(plain "$skill/assets/release-report.yml") <(plain .github/workflows/release-report.yml); then
    echo "error: .github/workflows/release-report.yml differs from $skill/assets/release-report.yml" >&2
    exit 1
fi
echo "release-report.yml matches the copy in the skill"
