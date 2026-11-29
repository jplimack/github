#!/usr/bin/env bash
# Detect and prepare the Node toolchain for a project directory.
#   node-setup.sh detect <dir> <package-manager|auto> <node-version|""> prints key=value lines
#   node-setup.sh prepare <dir> <package-manager>                         makes the package manager available
#   node-setup.sh install <dir> <package-manager>                         installs dependencies from the lockfile
set -euo pipefail

readonly DEFAULT_NODE_VERSION='lts/*'
readonly PNPM_VERSION=${NODE_SETUP_PNPM_VERSION:-10.30.1}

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

# prepare installs pnpm globally at the declared version (setup-node probes the pnpm store from the
# repository root, where a corepack shim would not know the project's version), and uses corepack
# for other managers that declare a version.
prepare() {
  local dir=$1 pm=$2 declared version
  declared=$(package_field "${dir}" '.packageManager')
  if [[ ${pm} == pnpm ]]; then
    version=${PNPM_VERSION}
    if [[ ${declared} == pnpm@* ]]; then
      version=${declared#pnpm@}
      version=${version%%+*}
    fi
    npm install --global "pnpm@${version}"
  elif [[ -n ${declared} ]]; then
    command -v corepack >/dev/null 2>&1 || npm install --global corepack
    corepack enable
  fi
}

install_dependencies() {
  local dir=$1 pm=$2
  cd "${dir}"
  case ${pm} in
    npm)
      if [[ -f package-lock.json ]]; then npm ci; else npm install; fi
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
