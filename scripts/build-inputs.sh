#!/usr/bin/env bash
# Emit the build-inputs predicate: every workflow, composite action, third-party action and docker image
# reachable through `uses:` from the entry workflows (transitively), each with its resolved commit SHA,
# plus tool versions and base image digests. Schema: docs/attestation-predicates.md.
set -euo pipefail

readonly HEX40='^[0-9a-f]{40}$'
readonly SCHEMA_VERSION=1
readonly PREDICATE_TYPE=https://jplimack.github.io/github/predicates/build-inputs/v1
readonly EXIT_UNPINNED=3
HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
readonly FETCH=${BUILD_INPUTS_FETCH:-${HERE}/build-inputs-fetch.sh}
WORK=''
GIT_CALLS=0

usage() {
  cat >&2 <<'EOF'
usage: build-inputs.sh --root DIR --repo OWNER/NAME --sha SHA [options]
  --root DIR        checkout of the repository that holds the workflows (local ./ paths resolve here)
  --repo OWNER/NAME repository of that checkout
  --sha SHA         commit the checkout is at
  --ref REF         ref the run was started from, recorded as is
  --entry PATH      entry workflow, relative to --root (repeatable)
  --all             every workflow in .github/workflows (release manifests)
  --tools-file TSV  run-tool's tool<TAB>image<TAB>digest rows
  --lock FILE       tools/images.lock, to add the version of each tool in --tools-file
  --tool NAME=VER   tool version to record, for example go=1.27.1 (repeatable)
  --image REF       base image to record, for example alpine@sha256:... (repeatable)
  --print-type      print the predicate type URI and exit
  --strict          exit 3 when any third-party reference is not pinned to a full commit SHA
Prints the predicate JSON on stdout and the number of git calls on stderr.
EOF
}

die() {
  echo "error: $1" >&2
  exit 1
}

# add_entry <uses> <kind> <origin> <repo> <path> <ref> <sha> <pinned> <version> <sha256> <via>
add_entry() {
  jq -nc --arg uses "$1" --arg kind "$2" --arg origin "$3" --arg repository "$4" --arg path "$5" \
    --arg ref "$6" --arg sha "$7" --argjson pinned "$8" --arg version "$9" --arg sha256 "${10}" --arg via "${11}" '
    {uses: $uses, kind: $kind, origin: $origin, repository: $repository, path: $path, ref: $ref, sha: $sha,
     pinned: $pinned}
    + (if $version != "" then {version: $version} else {} end)
    + (if $sha256 != "" then {sha256: $sha256} else {} end)
    + (if $via != "" then {via: $via} else {} end)' >>"${WORK}/uses.jsonl"
}

# seen <key> succeeds when the key was visited before, and records it otherwise.
seen() {
  grep -Fxq -- "$1" "${WORK}/seen" 2>/dev/null && return 0
  echo "$1" >>"${WORK}/seen"
  return 1
}

# list_uses prints "<value><TAB><version comment>" for every uses: and docker image: line on stdin.
list_uses() {
  local line value version is_image
  while IFS= read -r line; do
    is_image=false
    if [[ ${line} =~ ^[[:space:]-]*uses:[[:space:]]*(.*)$ ]]; then
      value=${BASH_REMATCH[1]}
    elif [[ ${line} =~ ^[[:space:]]*image:[[:space:]]*(.*)$ ]]; then
      value=${BASH_REMATCH[1]}
      is_image=true
    else
      continue
    fi
    version=''
    if [[ ${value} =~ ^(.*[^[:space:]])[[:space:]]+#[[:space:]]*(.*)$ ]]; then
      version=${BASH_REMATCH[2]}
      value=${BASH_REMATCH[1]}
    fi
    value=${value//\"/}
    value=${value//\'/}
    [[ ${is_image} == true && ${value} != docker://* ]] && continue
    printf '%s\t%s\n' "${value}" "${version}"
  done
}

# resolve_ref <repo> <ref> prints the commit SHA of a ref, using git rather than the REST API.
resolve_ref() {
  local repo=$1 ref=$2
  if [[ ${ref} =~ ${HEX40} ]]; then
    echo "${ref}"
    return 0
  fi
  GIT_CALLS=$((GIT_CALLS + 1))
  "${FETCH}" resolve "${repo}" "${ref}"
}

# fetch_file <repo> <sha> <path> <dest> copies a file of a remote commit to dest; fails when it is absent.
fetch_file() {
  GIT_CALLS=$((GIT_CALLS + 1))
  "${FETCH}" file "$1" "$2" "$3" >"$4"
}

# scan_file <file> <repo> <sha> <mode:local|remote> <via>
scan_file() {
  local file=$1 repo=$2 sha=$3 mode=$4 via=$5 value version
  while IFS=$'\t' read -r value version; do
    visit "${value}" "${version}" "${repo}" "${sha}" "${mode}" "${via}"
  done < <(list_uses <"${file}")
}

visit_docker() { # <uses> <via>
  local image=${1#docker://} pinned=false
  [[ ${image} == *@sha256:* ]] && pinned=true
  seen "docker:${image}" || add_entry "$1" docker third-party "${image%%@*}" '' '' "${image#*@}" "${pinned}" '' '' "$2"
}

visit_local() { # <path> <repo> <sha> <mode> <via>
  local path=${1#./} repo=$2 sha=$3 mode=$4 via=$5 file kind=workflow sum=''
  path=${path#.jp/}
  path=${path%/}
  if [[ ${mode} == remote ]]; then
    visit_remote "${repo}/${path}@${sha}" '' "${repo}" "${sha}" "${via}"
    return
  fi
  if [[ -d ${ROOT}/${path} ]]; then
    kind=action
    file=${ROOT}/${path}/action.yml
    [[ -f ${file} ]] || file=${ROOT}/${path}/action.yaml
  else
    file=${ROOT}/${path}
  fi
  [[ -f ${file} ]] || die "${via:-entry}: local reference '${path}' does not exist under ${ROOT}"
  seen "${repo}@${sha}:${path}" && return 0
  sum=$(sha256sum "${file}" | cut -d' ' -f1)
  add_entry "./${path}" "${kind}" self "${repo}" "${path}" "${sha}" "${sha}" true '' "${sum}" "${via}"
  scan_file "${file}" "${repo}" "${sha}" local "./${path}"
}

visit_remote() { # <owner/repo[/path]@ref> <version> <ctx repo> <ctx sha> <via>
  local spec=$1 version=$2 via=$5 ref repo path='' rest origin=third-party sha pinned=false kind=action file
  ref=${spec##*@}
  rest=${spec%@*}
  repo=$(cut -d/ -f1-2 <<<"${rest}")
  [[ ${rest} == "${repo}" ]] || path=${rest#"${repo}"/}
  [[ ${repo} == "${SELF_REPO}" ]] && origin=self
  [[ ${ref} =~ ${HEX40} ]] && pinned=true
  sha=$(resolve_ref "${repo}" "${ref}") || die "cannot resolve ${spec}"
  [[ ${path} == *.yml || ${path} == *.yaml ]] && kind=workflow
  seen "${repo}@${sha}:${path}" && return 0
  add_entry "${spec}" "${kind}" "${origin}" "${repo}" "${path}" "${ref}" "${sha}" "${pinned}" "${version}" '' "${via}"

  file=${WORK}/remote.$(wc -l <"${WORK}/seen" | tr -d ' ')
  if [[ ${kind} == workflow ]]; then
    fetch_file "${repo}" "${sha}" "${path}" "${file}" || return 0
  else
    fetch_file "${repo}" "${sha}" "${path:+${path}/}action.yml" "${file}" 2>/dev/null ||
      fetch_file "${repo}" "${sha}" "${path:+${path}/}action.yaml" "${file}" 2>/dev/null || return 0
  fi
  scan_file "${file}" "${repo}" "${sha}" remote "${spec}"
}

# visit <value> <version> <ctx repo> <ctx sha> <ctx mode> <via>
visit() {
  case $1 in
    ./*) visit_local "$1" "$3" "$4" "$5" "$6" ;;
    docker://*) visit_docker "$1" "$6" ;;
    *@*) visit_remote "$1" "$2" "$3" "$4" "$6" ;;
    *) die "unrecognised uses: '$1'" ;;
  esac
}

# tools_json <tools-file> <lock> <name=version>... prints the tools array.
tools_json() {
  local tsv=$1 lock=$2 tool image digest version
  shift 2
  {
    if [[ -n ${tsv} && -s ${tsv} ]]; then
      sort -u "${tsv}" | while IFS=$'\t' read -r tool image digest; do
        version=''
        [[ -n ${lock} ]] && version=$("${HERE}/lock-lookup.sh" --field tag "${lock}" "${tool}" 2>/dev/null || true)
        jq -nc --arg name "${tool}" --arg image "${image}" --arg digest "${digest}" --arg version "${version}" \
          '{name: $name, image: $image, digest: $digest} + (if $version != "" and $version != "unknown" then {version: $version} else {} end)'
      done
    fi
    for tool in "$@"; do
      jq -nc --arg name "${tool%%=*}" --arg version "${tool#*=}" '{name: $name, version: $version}'
    done
  } | jq -s .
}

images_json() {
  local ref
  for ref in "$@"; do
    jq -nc --arg ref "${ref}" '{ref: $ref, digest: (if ($ref | test("@sha256:")) then ($ref | sub("^.*@"; "")) else "" end),
      pinned: ($ref | test("@sha256:[0-9a-f]{64}$"))}'
  done | jq -s .
}

main() {
  local root='' repo='' sha='' ref='' tools_file='' lock='' strict=false all=false
  local entries=() tools=() images=()
  while [[ $# -gt 0 ]]; do
    case $1 in
      --root) root=${2:?--root needs a value}; shift 2 ;;
      --repo) repo=${2:?--repo needs a value}; shift 2 ;;
      --sha) sha=${2:?--sha needs a value}; shift 2 ;;
      --ref) ref=${2:?--ref needs a value}; shift 2 ;;
      --entry) entries+=("${2:?--entry needs a value}"); shift 2 ;;
      --all) all=true; shift ;;
      --tools-file) tools_file=${2:?--tools-file needs a value}; shift 2 ;;
      --lock) lock=${2:?--lock needs a value}; shift 2 ;;
      --tool) tools+=("${2:?--tool needs a value}"); shift 2 ;;
      --image) images+=("${2:?--image needs a value}"); shift 2 ;;
      --strict) strict=true; shift ;;
      --print-type) echo "${PREDICATE_TYPE}"; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${root} && -n ${repo} && ${sha} =~ ${HEX40} ]] || { usage; return 2; }
  ROOT=$(cd "${root}" && pwd)
  readonly ROOT
  readonly SELF_REPO=${repo}
  if [[ ${all} == true ]]; then
    local wf
    for wf in "${ROOT}"/.github/workflows/*.y*ml; do
      [[ -e ${wf} ]] && entries+=(".github/workflows/$(basename "${wf}")")
    done
  fi
  [[ ${#entries[@]} -gt 0 ]] || die "no entry workflow: pass --entry or --all"

  WORK=$(mktemp -d)
  trap 'rm -rf "${WORK}"' EXIT
  : >"${WORK}/uses.jsonl"
  : >"${WORK}/seen"
  local entry
  for entry in "${entries[@]}"; do
    visit_local "./${entry}" "${repo}" "${sha}" local ''
  done

  local tools_out images_out
  tools_out=$(tools_json "${tools_file}" "${lock}" "${tools[@]+"${tools[@]}"}")
  images_out=$(images_json "${images[@]+"${images[@]}"}")
  local predicate
  predicate=$(jq -n --slurpfile uses "${WORK}/uses.jsonl" --argjson tools "${tools_out}" --argjson images "${images_out}" \
    --arg repo "${repo}" --arg sha "${sha}" --arg ref "${ref}" --argjson version "${SCHEMA_VERSION}" \
    --argjson entries "$(printf '%s\n' "${entries[@]}" | jq -R . | jq -s .)" '
    ($uses | map(select(.pinned | not) | .uses) + ($images | map(select(.pinned | not) | .ref))) as $unpinned
    | {schemaVersion: $version,
       source: {repository: $repo, sha: $sha, ref: $ref},
       entrypoints: $entries,
       uses: $uses,
       tools: $tools,
       baseImages: $images,
       unpinned: $unpinned,
       counts: {workflows: ($uses | map(select(.kind == "workflow")) | length),
                actions: ($uses | map(select(.kind == "action")) | length),
                docker: ($uses | map(select(.kind == "docker")) | length),
                thirdParty: ($uses | map(select(.origin == "third-party")) | length),
                unpinned: ($unpinned | length)}}')
  echo "${predicate}"
  echo "build-inputs: ${GIT_CALLS} git call(s)" >&2
  if [[ ${strict} == true && $(jq -r '.unpinned | length' <<<"${predicate}") -gt 0 ]]; then
    echo "error: not pinned to a full commit SHA: $(jq -r '.unpinned | join(", ")' <<<"${predicate}")" >&2
    return "${EXIT_UNPINNED}"
  fi
}

main "$@"
