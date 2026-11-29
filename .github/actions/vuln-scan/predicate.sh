#!/usr/bin/env bash
# Build an in-toto vulnerability scan predicate (https://in-toto.io/attestation/vulns/v0.1) from a Trivy
# JSON report, recording the scanner image, database date and the threshold that was applied.
set -euo pipefail

usage() {
  echo 'usage: predicate.sh <trivy.json> <db-metadata.json|""> <scanner-image> <scanner-version> <threshold> <target>' >&2
}

main() {
  if [[ $# -ne 6 ]]; then
    usage
    return 1
  fi
  local report=$1 dbmeta=$2 image=$3 version=$4 threshold=$5 target=$6 db='{}'
  [[ -n ${dbmeta} && -f ${dbmeta} ]] && db=$(jq -c '{version: (.Version | tostring), lastUpdate: .UpdatedAt}' "${dbmeta}")
  jq -n --slurpfile r "${report}" --argjson db "${db}" --arg image "${image}" --arg version "${version}" \
    --arg threshold "${threshold}" --arg target "${target}" '
    {
      scanner: {
        uri: $image,
        version: $version,
        db: $db,
        result: [$r[0].Results[]?.Vulnerabilities[]?
          | {id: .VulnerabilityID, severity: [{method: "Trivy", score: .Severity}],
             annotations: {package: .PkgName, installed: .InstalledVersion, fixed: (.FixedVersion // "")}}]
      },
      metadata: {target: $target, failOnSeverity: $threshold}
    }'
}

main "$@"
