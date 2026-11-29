#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly PUSH="${HERE}/../../scripts/oci-push.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT
readonly DIGEST=sha256:1111111111111111111111111111111111111111111111111111111111111111

# Fake helm: `package` writes a .tgz, `push` reports what it pushed. Fake oras: `push` reports a digest.
cat >"${TMP}/helm" <<FAKE
#!/usr/bin/env bash
echo "\$*" >>"${TMP}/calls"
case \$1 in
  package) dest=\${4:-.}; : >"\${dest}/good-app-0.1.0.tgz"; echo "Successfully packaged chart" ;;
  push) printf 'Pushed: %s/good-app:0.1.0\nDigest: ${DIGEST}\n' "\${3#oci://}" ;;
esac
FAKE
cat >"${TMP}/oras" <<FAKE
#!/usr/bin/env bash
echo "\$*" >>"${TMP}/calls"
printf 'Pushed [registry] %s\nDigest: ${DIGEST}\n' "\$2"
FAKE
chmod +x "${TMP}/helm" "${TMP}/oras"
export HELM_BIN="${TMP}/helm" ORAS_BIN="${TMP}/oras"
mkdir -p "${TMP}/chart"
echo "name: good-app" >"${TMP}/chart/Chart.yaml"
echo data >"${TMP}/a.txt"

assert_status "helm packages and pushes" 0 "${PUSH}" helm "${TMP}/chart" ghcr.io/o/charts "${TMP}/work"
assert_contains "prints the chart repository and digest" "${OUT}" "ghcr.io/o/charts/good-app ${DIGEST}"
assert_contains "pushes to the OCI base" "$(cat "${TMP}/calls")" "push ${TMP}/work/good-app-0.1.0.tgz oci://ghcr.io/o/charts"
assert_status "a directory without Chart.yaml is refused" 1 "${PUSH}" helm "${TMP}/work" ghcr.io/o/charts "${TMP}/work2"
assert_status "oras pushes files with an artifact type" 0 "${PUSH}" oras ghcr.io/o/art sha-abc application/vnd.test.v1 "${TMP}/a.txt:text/plain"
assert_contains "prints repository and digest" "${OUT}" "ghcr.io/o/art ${DIGEST}"
assert_contains "passes the artifact type" "$(tail -1 "${TMP}/calls")" "--artifact-type application/vnd.test.v1"
assert_status "a missing file is refused" 1 "${PUSH}" oras ghcr.io/o/art sha-abc application/vnd.test.v1 "${TMP}/none.txt"
printf '#!/usr/bin/env bash\necho "no digest here"\n' >"${TMP}/oras"
assert_status "a push that reports no digest fails" 1 "${PUSH}" oras ghcr.io/o/art sha-abc application/vnd.test.v1 "${TMP}/a.txt"
assert_contains "says so" "${OUT}" "did not report a digest"
assert_status "an unknown subcommand is a usage error" 2 "${PUSH}" nope
assert_status "helm with missing arguments is a usage error" 2 "${PUSH}" helm "${TMP}/chart"
finish
