#!/usr/bin/env bash
# Check that commit messages work with release-please and predict the release they cause.
#   validate-commits.sh message < message.txt       analyse one commit message
#   validate-commits.sh check --base SHA --head SHA [options]   analyse a pull request
# The prediction mirrors release-please v17: only visible changelog types (or breaking changes) make a
# release, and the bump follows the default versioning strategy with the pre-major flags from the config.
set -euo pipefail

readonly DEFAULT_TYPES='feat fix perf refactor test build ci chore docs style revert'
readonly DEFAULT_VISIBLE='feat fix perf revert'
readonly SUBJECT_RE='^([A-Za-z]+)(\(([^()]*)\))?(!)?:(.*)$'
readonly SEMVER_RE='^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$'
readonly MAX_CELL=80
readonly MAX_ROWS=50

KNOWN_TYPES=${DEFAULT_TYPES}
VISIBLE_TYPES=${DEFAULT_VISIBLE}
BUMP_MINOR_PRE_MAJOR=false
BUMP_PATCH_PRE_MAJOR=false
SINGLE_PACKAGE=true

M_PROBLEMS=()
M_CLASS=ignored
M_VISIBLE=false
M_RELEASE_AS=''

usage() {
  cat >&2 <<'EOF'
usage: validate-commits.sh message < message.txt
       validate-commits.sh check --base SHA --head SHA [--title TITLE] [--merge-method rebase|squash|both]
                                 [--config FILE] [--manifest FILE] [--base-ref NAME] [--report FILE] [--output FILE]
EOF
}

safe() { # neutralise user text for markdown: no backticks, pipes or newlines, bounded length
  local s=${1//\`/\'}
  s=${s//|/ }
  s=${s//$'\n'/ }
  if ((${#s} > MAX_CELL)); then s="${s:0:MAX_CELL-3}..."; fi
  printf '%s' "${s}"
}

has_word() { [[ " $1 " == *" $2 "* ]]; }

load_config() {
  local file=$1
  [[ -f ${file} ]] || return 0
  if jq -e '."changelog-sections"' "${file}" >/dev/null; then
    VISIBLE_TYPES=$(jq -r '[."changelog-sections"[] | select(.hidden != true) | .type] | join(" ")' "${file}")
    KNOWN_TYPES="${DEFAULT_TYPES} $(jq -r '[."changelog-sections"[].type] | join(" ")' "${file}")"
  fi
  BUMP_MINOR_PRE_MAJOR=$(jq -r '."bump-minor-pre-major" // false' "${file}")
  BUMP_PATCH_PRE_MAJOR=$(jq -r '."bump-patch-for-minor-pre-major" // false' "${file}")
  if [[ $(jq -r '(.packages // {}) | length' "${file}") -gt 1 ]]; then SINGLE_PACKAGE=false; fi
}

# analyze_message <message> fills M_PROBLEMS, M_CLASS (ignored|breaking|feat|other), M_VISIBLE, M_RELEASE_AS.
analyze_message() {
  local message=$1 subject body line type scope_group scope bang rest value
  M_PROBLEMS=()
  M_CLASS=ignored
  M_VISIBLE=false
  M_RELEASE_AS=''
  subject=${message%%$'\n'*}
  body=${message#"${subject}"}

  if [[ ${subject} =~ ^(fixup|squash|amend)!\  ]]; then
    M_PROBLEMS+=("autosquash commit: squash it into its target with \`git rebase -i --autosquash\`")
    return 0
  fi
  if [[ ! ${subject} =~ ${SUBJECT_RE} ]]; then
    M_PROBLEMS+=("subject is not \`type(scope)!: description\`")
    return 0
  fi
  type=${BASH_REMATCH[1]} scope_group=${BASH_REMATCH[2]} scope=${BASH_REMATCH[3]} bang=${BASH_REMATCH[4]} rest=${BASH_REMATCH[5]}

  if ! has_word "${KNOWN_TYPES}" "${type}"; then
    if has_word "${KNOWN_TYPES}" "${type,,}"; then
      M_PROBLEMS+=("type \`$(safe "${type}")\` must be lowercase")
    else
      M_PROBLEMS+=("unknown type \`$(safe "${type}")\` (use ${KNOWN_TYPES// /, })")
    fi
  fi
  if [[ -n ${scope_group} && -z ${scope} ]]; then M_PROBLEMS+=("scope is empty"); fi
  if [[ -z ${rest//[[:space:]]/} ]]; then
    M_PROBLEMS+=("description is empty")
  elif [[ ${rest} != ' '* ]]; then
    M_PROBLEMS+=("missing space after the colon")
  fi

  M_CLASS=other
  [[ ${type} == feat ]] && M_CLASS=feat
  [[ -n ${bang} ]] && M_CLASS=breaking
  while IFS= read -r line; do
    if [[ ${line} =~ ^BREAKING[\ -]CHANGE:\ *. ]]; then
      M_CLASS=breaking
    elif [[ ${line} =~ ^[Bb]reaking[\ -][Cc]hange: ]]; then
      M_PROBLEMS+=("breaking-change footer must be uppercase \`BREAKING CHANGE:\`; release-please ignores this one")
    elif [[ ${line} =~ ^Release-As:[[:space:]]*(.*[^[:space:]])?[[:space:]]*$ ]]; then
      value=${BASH_REMATCH[1]}
      if [[ ${value} =~ ${SEMVER_RE} ]]; then
        M_RELEASE_AS=${value}
      else
        M_PROBLEMS+=("Release-As \`$(safe "${value}")\` is not a semantic version like 1.2.3 (no leading v); release-please would fail")
      fi
    fi
  done <<<"${body}"
  if [[ ${M_CLASS} == breaking ]] || has_word "${VISIBLE_TYPES}" "${type}"; then M_VISIBLE=true; fi
}

bump_version() { # <version> <major|minor|patch>
  local major minor patch
  IFS=. read -r major minor patch <<<"${1%%[-+]*}"
  case $2 in
    major)
      if [[ ${major} -eq 0 && ${BUMP_MINOR_PRE_MAJOR} == true ]]; then echo "0.$((minor + 1)).0"; else echo "$((major + 1)).0.0"; fi
      ;;
    minor)
      if [[ ${major} -eq 0 && ${BUMP_PATCH_PRE_MAJOR} == true ]]; then echo "${major}.${minor}.$((patch + 1))"; else echo "${major}.$((minor + 1)).0"; fi
      ;;
    *) echo "${major}.${minor}.$((patch + 1))" ;;
  esac
}

effective_level() { # <old> <new>: the level the version really moved, after pre-major rules
  local old_major old_minor new_major new_minor
  IFS=. read -r old_major old_minor _ <<<"${1%%[-+]*}"
  IFS=. read -r new_major new_minor _ <<<"$2"
  if [[ ${old_major} != "${new_major}" ]]; then echo major; elif [[ ${old_minor} != "${new_minor}" ]]; then echo minor; else echo patch; fi
}

# predict <latest-version-or-empty> <classes> <visible-flags> <release-as-or-empty>
# Prints "<level>\t<next version>"; level is none, patch, minor, major or release-as.
predict() {
  local latest=$1 classes=$2 visible=$3 release_as=$4 level=patch class
  if [[ -n ${release_as} ]]; then
    printf 'release-as\t%s\n' "${release_as}"
    return 0
  fi
  if [[ ${visible} != *true* ]]; then
    printf 'none\t\n'
    return 0
  fi
  for class in ${classes}; do
    [[ ${class} == breaking ]] && level=major
    [[ ${class} == feat && ${level} == patch ]] && level=minor
  done
  if [[ -n ${latest} && ${SINGLE_PACKAGE} == true ]]; then
    local next
    next=$(bump_version "${latest}" "${level}")
    printf '%s\t%s\n' "$(effective_level "${latest}" "${next}")" "${next}"
  else
    printf '%s\t\n' "${level}"
  fi
}

latest_version() { # <base> <manifest>: manifest at base, else newest vX.Y.Z tag reachable from base
  local base=$1 manifest=$2 version=''
  version=$(git show "${base}:${manifest}" 2>/dev/null | jq -r '.["."] // empty' 2>/dev/null) || version=''
  if [[ -z ${version} ]]; then
    version=$(git tag --merged "${base}" --sort=-v:refname --list 'v[0-9]*.[0-9]*.[0-9]*' 2>/dev/null |
      grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1) || version=''
    version=${version#v}
  fi
  printf '%s' "${version}"
}

describe_prediction() { # <latest> <level> <next>
  local latest=$1 level=$2 next=$3
  case ${level} in
    none) echo "no release: every change is a hidden type (${HIDDEN_LIST})" ;;
    release-as) echo "release ${next} (forced by a \`Release-As\` footer)" ;;
    *) if [[ -n ${next} && -n ${latest} ]]; then echo "${level} bump, ${latest} to ${next}"; else echo "${level} bump"; fi ;;
  esac
}

cmd_message() {
  local message
  message=$(cat)
  analyze_message "${message}"
  printf 'class: %s\nvisible: %s\nrelease-as: %s\n' "${M_CLASS}" "${M_VISIBLE}" "${M_RELEASE_AS}"
  local problem
  for problem in "${M_PROBLEMS[@]}"; do printf 'problem: %s\n' "${problem}"; done
  [[ ${#M_PROBLEMS[@]} -eq 0 ]]
}

render_report() {
  local status=$1 checked=$2 method_text=$3
  local row
  echo "### Conventional commits: ${status}"
  echo
  echo "Checked ${checked} for release-please (merge method: ${method_text})."
  echo
  if [[ ${#BAD_ROWS[@]} -gt 0 || -n ${TITLE_PROBLEM} ]]; then
    echo "| What | Text | Problem |"
    echo "|---|---|---|"
    if [[ -n ${TITLE_PROBLEM} ]]; then echo "| PR title | \`$(safe "${TITLE}")\` | ${TITLE_PROBLEM} |"; fi
    local shown=0
    for row in "${BAD_ROWS[@]}"; do
      if ((shown >= MAX_ROWS)); then
        echo "| ... | ${#BAD_ROWS[@]} commits have problems, showing ${MAX_ROWS} | |"
        break
      fi
      echo "${row}"
      shown=$((shown + 1))
    done
    echo
  fi
  echo "**Predicted release:**"
  [[ -z ${COMMIT_PREDICTION} ]] || echo "- rebase merge (each commit is read): ${COMMIT_PREDICTION}"
  [[ -z ${TITLE_PREDICTION} ]] || echo "- squash merge (the PR title is read): ${TITLE_PREDICTION}"
  echo
  if [[ ${status} == failed ]]; then
    echo "**How to fix**"
    if [[ ${#BAD_ROWS[@]} -gt 0 ]]; then
      echo "- Commits: run \`git rebase -i origin/${BASE_REF}\`, change \`pick\` to \`reword\` on each commit listed above, write a message like \`feat(scope): add thing\`, then \`git push --force-with-lease\`. Squash \`fixup!\` commits with \`--autosquash\`."
    fi
    if [[ -n ${TITLE_PROBLEM} ]]; then
      echo "- Title: edit the PR title to \`type(scope): description\`, for example \`fix: handle empty input\`."
    fi
    echo
  fi
  echo "**At merge**"
  echo "- Rebase merge: GitHub keeps every commit message, so release-please reads each one and the PR title is ignored."
  echo "- Squash merge: GitHub makes one commit titled with the PR title, so release-please reads only the title."
  echo "- Hidden types (${HIDDEN_LIST}) never cause a release on their own; a \`!\` or \`BREAKING CHANGE:\` always does."
}

cmd_check() {
  local base='' head='' method=both config=release-please-config.json manifest=.release-please-manifest.json
  local report='' output='' BASE_REF=main TITLE=''
  while [[ $# -gt 0 ]]; do
    [[ $# -ge 2 ]] || { usage; return 1; }
    case $1 in
      --base) base=$2 ;;
      --head) head=$2 ;;
      --title) TITLE=$2 ;;
      --merge-method) method=$2 ;;
      --config) config=$2 ;;
      --manifest) manifest=$2 ;;
      --base-ref) BASE_REF=$2 ;;
      --report) report=$2 ;;
      --output) output=$2 ;;
      *) usage; return 1 ;;
    esac
    shift 2
  done
  [[ -n ${base} && -n ${head} ]] || { usage; return 1; }
  [[ ${method} =~ ^(rebase|squash|both)$ ]] || { echo "error: merge-method must be rebase, squash or both" >&2; return 1; }
  load_config "${config}"

  local hidden='' type
  for type in ${KNOWN_TYPES}; do has_word "${VISIBLE_TYPES}" "${type}" || has_word "${hidden}" "${type}" || hidden="${hidden:+${hidden} }${type}"; done
  HIDDEN_LIST=${hidden// /, }

  local valid=true classes='' visibles='' release_as='' sha message subject count=0
  BAD_ROWS=()
  TITLE_PROBLEM=''
  COMMIT_PREDICTION=''
  TITLE_PREDICTION=''
  local latest
  latest=$(latest_version "${base}" "${manifest}")

  if [[ ${method} != squash ]]; then
    while IFS= read -r sha; do
      [[ -n ${sha} ]] || continue
      count=$((count + 1))
      message=$(git log -1 --format=%B "${sha}")
      subject=${message%%$'\n'*}
      analyze_message "${message}"
      classes+=" ${M_CLASS}"
      visibles+=" ${M_VISIBLE}"
      [[ -z ${M_RELEASE_AS} ]] || release_as=${M_RELEASE_AS}
      if [[ ${#M_PROBLEMS[@]} -gt 0 ]]; then
        valid=false
        local joined
        joined=$(printf '%s; ' "${M_PROBLEMS[@]}")
        BAD_ROWS+=("| \`${sha:0:7}\` | \`$(safe "${subject}")\` | ${joined%; } |")
      fi
    done < <(git log --reverse --no-merges --format=%H "${base}..${head}")
    local level next
    IFS=$'\t' read -r level next < <(predict "${latest}" "${classes}" "${visibles}" "${release_as}")
    COMMIT_PREDICTION=$(describe_prediction "${latest}" "${level}" "${next}")
    [[ ${count} -gt 0 ]] || COMMIT_PREDICTION='no commits to release'
  fi

  if [[ ${method} != rebase ]]; then
    analyze_message "${TITLE}"
    if [[ ${#M_PROBLEMS[@]} -gt 0 ]]; then
      valid=false
      TITLE_PROBLEM=$(printf '%s; ' "${M_PROBLEMS[@]}")
      TITLE_PROBLEM=${TITLE_PROBLEM%; }
    fi
    local tlevel tnext
    IFS=$'\t' read -r tlevel tnext < <(predict "${latest}" "${M_CLASS}" "${M_VISIBLE}" "${M_RELEASE_AS}")
    TITLE_PREDICTION=$(describe_prediction "${latest}" "${tlevel}" "${tnext}")
  fi

  local status=passed checked="${count} commits"
  [[ ${valid} == true ]] || status=failed
  [[ ${method} == squash ]] && checked='the PR title'
  [[ ${method} == both ]] && checked="${count} commits and the PR title"
  local text
  text=$(render_report "${status}" "${checked}" "${method}")
  if [[ -n ${report} ]]; then printf '%s\n' "${text}" >"${report}"; else printf '%s\n' "${text}"; fi
  if [[ -n ${output} ]]; then
    {
      echo "valid=${valid}"
      echo "bump=${level:-${tlevel:-none}}"
      echo "next-version=${next:-${tnext:-}}"
    } >>"${output}"
  fi
  [[ ${valid} == true ]]
}

main() {
  local cmd=${1:-}
  [[ $# -gt 0 ]] && shift
  case ${cmd} in
    message) cmd_message "$@" ;;
    check) cmd_check "$@" ;;
    *) usage; return 1 ;;
  esac
}

main "$@"
