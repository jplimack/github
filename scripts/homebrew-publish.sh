#!/usr/bin/env bash
# Write a generated formula or cask into a Homebrew tap repository and commit it.
#   homebrew-publish.sh --tap-url URL --file FILE --kind formula|cask --name NAME --version VERSION
#       [--private] [--mode direct|pr] [--workdir DIR] [--strategy FILE]
# direct pushes the commit to the tap's default branch; pr pushes a branch named <name>-<version> and prints it so a
# pull request can be opened. --private also installs lib/private_strategy.rb in the tap. An unchanged file is not an
# error: nothing is committed. env: TAP_TOKEN adds an Authorization header for https taps (never put it in the URL).
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly DEFAULT_STRATEGY="${SCRIPT_DIR}/../templates/homebrew/private_strategy.rb"

usage() {
  sed -n '2,8p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 1
}

AUTH=()
CLONE=''

# set_auth fills AUTH with the token header for https taps when TAP_TOKEN is set.
set_auth() {
  if [[ -n ${TAP_TOKEN:-} ]]; then
    AUTH=(-c "http.https://github.com/.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "${TAP_TOKEN}" | base64 | tr -d '\n')")
  fi
}

# tap_git runs git in the tap clone with the token header, if any.
tap_git() {
  git -C "${CLONE}" "${AUTH[@]+"${AUTH[@]}"}" "$@"
}

main() {
  local tap='' file='' kind='' name='' version='' private='' mode=direct workdir='' strategy=${DEFAULT_STRATEGY}
  while [[ $# -gt 0 ]]; do
    case $1 in
      --tap-url) tap=${2:?--tap-url needs a value}; shift 2 ;;
      --file) file=${2:?--file needs a value}; shift 2 ;;
      --kind) kind=${2:?--kind needs a value}; shift 2 ;;
      --name) name=${2:?--name needs a value}; shift 2 ;;
      --version) version=${2:?--version needs a value}; shift 2 ;;
      --private) private=yes; shift ;;
      --mode) mode=${2:?--mode needs a value}; shift 2 ;;
      --workdir) workdir=${2:?--workdir needs a value}; shift 2 ;;
      --strategy) strategy=${2:?--strategy needs a value}; shift 2 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${tap} && -n ${file} && -n ${kind} && -n ${name} && -n ${version} ]] || { usage; return 2; }
  [[ ${kind} == formula || ${kind} == cask ]] || die "--kind must be formula or cask"
  [[ ${mode} == direct || ${mode} == pr ]] || die "--mode must be direct or pr"
  [[ -f ${file} ]] || die "${file} not found"
  [[ -z ${private} || -f ${strategy} ]] || die "strategy file ${strategy} not found"
  [[ -n ${workdir} ]] || workdir=$(mktemp -d)

  CLONE="${workdir}/tap"
  rm -rf "${CLONE}"
  set_auth
  git clone --quiet --depth 1 "${AUTH[@]+"${AUTH[@]}"}" "${tap}" "${CLONE}"

  local dir=Formula
  [[ ${kind} == formula ]] || dir=Casks
  mkdir -p "${CLONE}/${dir}"
  cp "${file}" "${CLONE}/${dir}/${name}.rb"
  if [[ -n ${private} ]]; then
    mkdir -p "${CLONE}/lib"
    cp "${strategy}" "${CLONE}/lib/private_strategy.rb"
  fi

  tap_git add -A
  if tap_git diff --cached --quiet; then
    echo "unchanged: ${dir}/${name}.rb is already up to date" >&2
    echo "result=unchanged"
    return 0
  fi

  local default_branch branch
  default_branch=$(tap_git symbolic-ref --short HEAD)
  branch=${default_branch}
  if [[ ${mode} == pr ]]; then
    branch="${name}-${version}"
    tap_git checkout --quiet -b "${branch}"
  fi
  tap_git -c user.name="${GIT_AUTHOR_NAME:-release-bot}" -c user.email="${GIT_AUTHOR_EMAIL:-release-bot@users.noreply.github.com}" \
    commit --quiet -m "${name} ${version}"
  tap_git push --quiet origin "${branch}"
  echo "result=pushed"
  echo "branch=${branch}"
  echo "base=${default_branch}"
}

main "$@"
