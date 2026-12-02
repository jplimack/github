#!/usr/bin/env bash
# dry-run keeps a release from publishing: upload is switched off and signing is the throwaway kind.
# shellcheck disable=SC2016 # the searched text contains literal GitHub expressions, not shell expansions
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"

for wf in go-release node-release; do
  text=$(cat "${HERE}/../../.github/workflows/${wf}.yaml")
  has() { [[ ${text} == *"$1"* ]] && echo yes || echo no; }
  assert_eq "${wf}: dry-run is an input that defaults to off" yes "$(has "dry-run:
        description:")"
  assert_eq "${wf}: dry-run defaults to false" "false" "$(yq -r '.on.workflow_call.inputs."dry-run".default' "${HERE}/../../.github/workflows/${wf}.yaml")"
  assert_eq "${wf}: upload is ignored in a dry run" yes "$(has 'upload: ${{ inputs.upload && !inputs.dry-run }}')"
  assert_eq "${wf}: a dry run signs in test mode" yes "$(has "mode: \${{ inputs.dry-run && 'test' || inputs.attest-mode }}")"
done
assert_eq "node-release: publish is ignored in a dry run" yes "$([[ $(cat "${HERE}/../../.github/workflows/node-release.yaml") == *'if: inputs.publish && !inputs.dry-run'* ]] && echo yes || echo no)"
finish
