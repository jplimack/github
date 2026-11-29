#!/usr/bin/env bash
# Generate a Homebrew formula or cask for prebuilt release archives and print it.
#   homebrew-generate.sh --type formula|cask --name NAME --version VERSION --desc TEXT --homepage URL --license SPDX
#       --asset PLATFORM=URL=SHA256 [--asset ...] [--binary NAME] [--app NAME.app] [--test COMMAND] [--private]
# PLATFORM is macos-arm64, macos-amd64, linux-arm64 or linux-amd64 (casks are macOS only). --binary is the
# executable inside the archive (default NAME). --app is a cask's .app bundle. --test is the formula's test command
# (default "<name> --version"). --private reads release assets with a GitHub token (HOMEBREW_GITHUB_API_TOKEN):
# a formula uses the tap's private download strategy, a cask sends the token as a header.
set -euo pipefail

readonly PLATFORMS=(macos-arm64 macos-amd64 linux-arm64 linux-amd64)

usage() {
  sed -n '2,9p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 1
}

# class_name turns my-app into MyApp, the class a formula must define.
class_name() {
  local part out=''
  local -a parts
  IFS='-_.' read -r -a parts <<<"$1"
  for part in "${parts[@]}"; do
    out+="${part^}"
  done
  printf '%s' "${out}"
}

# asset_field <platform> <field 1=url 2=sha> prints the value for a platform, or nothing.
asset_field() {
  local want=$1 field=$2 entry platform rest
  for entry in "${ASSETS[@]+"${ASSETS[@]}"}"; do
    platform=${entry%%=*}
    rest=${entry#*=}
    if [[ ${platform} == "${want}" ]]; then
      if [[ ${field} == 1 ]]; then printf '%s' "${rest%=*}"; else printf '%s' "${rest##*=}"; fi
      return 0
    fi
  done
  return 0
}

formula_block() { # <os> <arch-block> <platform>
  local url sha
  url=$(asset_field "$3" 1)
  sha=$(asset_field "$3" 2)
  [[ -n ${url} ]] || return 0
  printf '    %s do\n      url "%s"%s\n      sha256 "%s"\n    end\n' "$2" "${url}" "${PRIVATE_USING}" "${sha}"
}

emit_formula() {
  local cls
  cls=$(class_name "${NAME}")
  [[ -z ${PRIVATE} ]] || printf 'require_relative "../lib/private_strategy"\n\n'
  printf 'class %s < Formula\n  desc "%s"\n  homepage "%s"\n  version "%s"\n  license "%s"\n\n' "${cls}" "${DESC}" "${HOMEPAGE}" "${VERSION}" "${LICENSE}"
  local os_block block
  for os_block in macos linux; do
    local -a blocks=()
    block=$(formula_block "${os_block}" on_arm "${os_block}-arm64")
    [[ -z ${block} ]] || blocks+=("${block}")
    block=$(formula_block "${os_block}" on_intel "${os_block}-amd64")
    [[ -z ${block} ]] || blocks+=("${block}")
    if [[ ${#blocks[@]} -gt 0 ]]; then
      printf '  on_%s do\n' "${os_block}"
      printf '%s\n' "${blocks[@]}"
      printf '  end\n\n'
    fi
  done
  printf '  def install\n    bin.install "%s"\n  end\n\n  test do\n    system "#{bin}/%s", "--version"\n  end\nend\n' "${BINARY}" "${TEST_CMD}"
}

cask_arch_block() { # <arch-block> <platform>
  local url sha
  url=$(asset_field "$2" 1)
  sha=$(asset_field "$2" 2)
  [[ -n ${url} ]] || return 0
  printf '  %s do\n    sha256 "%s"\n    url "%s"%s\n  end\n\n' "$1" "${sha}" "${url}" "${PRIVATE_HEADER}"
}

emit_cask() {
  printf 'cask "%s" do\n  version "%s"\n\n' "${NAME}" "${VERSION}"
  cask_arch_block on_arm macos-arm64
  cask_arch_block on_intel macos-amd64
  printf '  name "%s"\n  desc "%s"\n  homepage "%s"\n\n' "${NAME}" "${DESC}" "${HOMEPAGE}"
  if [[ -n ${APP} ]]; then
    printf '  app "%s"\n' "${APP}"
  else
    printf '  binary "%s"\n' "${BINARY}"
  fi
  printf 'end\n'
}

main() {
  local type='' NAME='' VERSION='' DESC='' HOMEPAGE='' LICENSE='' BINARY='' APP='' TEST_CMD='' PRIVATE=''
  ASSETS=()
  while [[ $# -gt 0 ]]; do
    case $1 in
      --type) type=${2:?--type needs a value}; shift 2 ;;
      --name) NAME=${2:?--name needs a value}; shift 2 ;;
      --version) VERSION=${2:?--version needs a value}; shift 2 ;;
      --desc) DESC=${2:?--desc needs a value}; shift 2 ;;
      --homepage) HOMEPAGE=${2:?--homepage needs a value}; shift 2 ;;
      --license) LICENSE=${2:?--license needs a value}; shift 2 ;;
      --asset) ASSETS+=("${2:?--asset needs a value}"); shift 2 ;;
      --binary) BINARY=${2:?--binary needs a value}; shift 2 ;;
      --app) APP=${2:?--app needs a value}; shift 2 ;;
      --test) TEST_CMD=${2:?--test needs a value}; shift 2 ;;
      --private) PRIVATE=yes; shift ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ ${type} == formula || ${type} == cask ]] || { usage; return 2; }
  [[ -n ${NAME} && -n ${VERSION} && -n ${DESC} && -n ${HOMEPAGE} && -n ${LICENSE} ]] || { usage; return 2; }
  [[ ${NAME} =~ ^[a-z0-9][a-z0-9._-]*$ ]] || die "name must be lowercase letters, digits, dots, dashes or underscores, got '${NAME}'"
  [[ ${VERSION} =~ ^[0-9A-Za-z][0-9A-Za-z._+-]*$ ]] || die "unusable version '${VERSION}'"
  [[ ${DESC} != *\"* && ${HOMEPAGE} != *\"* ]] || die "desc and homepage must not contain double quotes"
  [[ ${#ASSETS[@]} -gt 0 ]] || die "give at least one --asset PLATFORM=URL=SHA256"
  local entry platform rest sha known p
  for entry in "${ASSETS[@]}"; do
    [[ ${entry} == *=*=* ]] || die "asset '${entry}' is not PLATFORM=URL=SHA256"
    platform=${entry%%=*}
    rest=${entry#*=}
    sha=${rest##*=}
    known=false
    for p in "${PLATFORMS[@]}"; do [[ ${p} == "${platform}" ]] && known=true; done
    ${known} || die "unknown platform '${platform}' (use ${PLATFORMS[*]})"
    [[ ${rest%=*} == https://* ]] || die "asset url for ${platform} must be https"
    [[ ${sha} =~ ^[0-9a-f]{64}$ ]] || die "asset sha256 for ${platform} must be 64 hex characters"
  done
  [[ -n ${BINARY} ]] || BINARY=${NAME}
  [[ -n ${TEST_CMD} ]] || TEST_CMD=${NAME}

  PRIVATE_USING='' PRIVATE_HEADER=''
  if [[ -n ${PRIVATE} ]]; then
    PRIVATE_USING=', using: GitHubPrivateRepositoryReleaseDownloadStrategy'
    # shellcheck disable=SC2016 # Ruby interpolation for the cask, not a shell expansion
    PRIVATE_HEADER=$',\n        header: ["Accept: application/octet-stream", "Authorization: Bearer #{ENV.fetch("HOMEBREW_GITHUB_API_TOKEN")}"]'
  fi

  if [[ ${type} == formula ]]; then
    emit_formula
  else
    [[ -z $(asset_field linux-arm64 1)$(asset_field linux-amd64 1) ]] || die "a cask is macOS only; drop the linux assets"
    emit_cask
  fi
}

main "$@"
