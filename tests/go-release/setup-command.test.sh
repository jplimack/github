#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"

assert_setup_step "${HERE}/../../.github/workflows/go-release.yaml" 'actions/setup-go@' '- name: Build and package'
finish
