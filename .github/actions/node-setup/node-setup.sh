#!/usr/bin/env bash
# Detect and prepare the Node toolchain for a project directory.
#   node-setup.sh detect <dir> <package-manager|auto> <node-version|""> prints key=value lines
#   node-setup.sh prepare <dir> <package-manager>                         makes the package manager available
#   node-setup.sh install <dir> <package-manager>                         installs dependencies from the lockfile
set -euo pipefail

readonly DEFAULT_NODE_VERSION='lts/*'
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
# The package managers node-setup provides are pinned by tools/<name>/package-lock.json.
readonly TOOLS_DIR=${NODE_SETUP_TOOLS_DIR:-${SCRIPT_DIR}/tools}

usage() {
  echo 'usage: node-setup.sh detect <dir> <pm|auto> <node-version|""> | prepare <dir> <pm> | install <dir> <pm>' >&2
}

# package_field <dir> <jq-path> prints a package.json value, empty when absent.
package_field() {
  [[ -f "$1/package.json" ]] || return 0
  jq -r "$2 // empty" "$1/package.json"
}

detect_package_manager() {
  local dir=$1 requested=$2 declared
  if [[ ${requested} != auto ]]; then
    echo "${requested}"
    return 0
  fi
  declared=$(package_field "${dir}" '.packageManager')
  case ${declared} in
    pnpm@*) echo pnpm ;;
    yarn@*) echo yarn ;;
    npm@*) echo npm ;;
    *)
      if [[ -f "${dir}/pnpm-lock.yaml" ]]; then
        echo pnpm
      elif [[ -f "${dir}/yarn.lock" ]]; then
        echo yarn
      else
        echo npm
      fi
      ;;
  esac
}

# detect prints the package manager and the Node version source (input, .nvmrc, engines or the default).
detect() {
  local dir=$1 requested=$2 version=$3 version_file=''
  local pm
  pm=$(detect_package_manager "${dir}" "${requested}")
  case ${pm} in
    npm | pnpm | yarn) ;;
    *)
      echo "error: unsupported package manager '${pm}'" >&2
      return 1
      ;;
  esac
  if [[ -z ${version} ]]; then
    if [[ -f "${dir}/.nvmrc" ]]; then
      version_file="${dir}/.nvmrc"
    elif [[ -f "${dir}/.node-version" ]]; then
      version_file="${dir}/.node-version"
    elif [[ -n $(package_field "${dir}" '.engines.node') ]]; then
      version_file="${dir}/package.json"
    else
      version=${DEFAULT_NODE_VERSION}
    fi
  fi
  echo "package-manager=${pm}"
  echo "node-version=${version}"
  echo "node-version-file=${version_file}"
}

# install_tool <pnpm|corepack> installs one pinned package manager with npm ci and puts it first on PATH,
# for this process and (on a runner) for the steps that follow. Each tool has its own directory and
# lockfile because both packages claim the same `pnpm` binary name.
install_tool() {
  local dir=${TOOLS_DIR}/$1
  (cd "${dir}" && npm ci --ignore-scripts --no-audit --no-fund)
  export PATH="${dir}/node_modules/.bin:${PATH}"
  [[ -z ${GITHUB_PATH:-} ]] || echo "${dir}/node_modules/.bin" >>"${GITHUB_PATH}"
}

# prepare makes the package manager available. pnpm comes from the pinned tools (setup-node probes the pnpm
# store from the repository root, where a corepack shim would not know the project's version) and switches
# to the version a project declares in packageManager. Other managers that declare a version use corepack.
prepare() {
  local dir=$1 pm=$2 declared
  declared=$(package_field "${dir}" '.packageManager')
  if [[ ${pm} == pnpm ]]; then
    install_tool pnpm
  elif [[ -n ${declared} ]]; then
    command -v corepack >/dev/null 2>&1 || install_tool corepack
    corepack enable
  fi
}

install_dependencies() {
  local dir=$1 pm=$2
  cd "${dir}"
  case ${pm} in
    npm)
      if [[ ! -f package-lock.json ]]; then
        echo 'error: package-lock.json is required: node-setup installs with npm ci so every dependency is pinned by hash' >&2
        return 1
      fi
      npm ci
      ;;
    pnpm) pnpm install --frozen-lockfile ;;
    yarn)
      if [[ $(yarn --version) == 1.* ]]; then yarn install --frozen-lockfile; else yarn install --immutable; fi
      ;;
    *)
      echo "error: unsupported package manager '${pm}'" >&2
      return 1
      ;;
  esac
}

main() {
  case ${1:-} in
    detect) [[ $# -eq 4 ]] && detect "$2" "$3" "$4" ;;
    prepare) [[ $# -eq 3 ]] && prepare "$2" "$3" ;;
    install) [[ $# -eq 3 ]] && install_dependencies "$2" "$3" ;;
    *)
      usage
      return 1
      ;;
  esac || {
    usage
    return 1
  }
}

main "$@"
