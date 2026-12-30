#!/usr/bin/env sh

REF_NAME=$1
OLD_COMMIT=$2
NEW_COMMIT=$3

# allow top level changes to branches other than master
[ "$REF_NAME" = 'refs/heads/master' ] || exit 0

# allow MarkUs itself to make any changes without error (see config/application.rb)
[ -n "$SKIP_LOCAL_GIT_HOOKS" ] && exit 0

# Paths are compared as fixed strings, since a file name may contain characters that are special in a pattern.

# Print the lines of .required for the assignment folder $1
requirements_for() {
  printf '%s\n' "$REQUIREMENTS" | while IFS= read -r line; do
    case "$line" in
      "$1"/*) printf '%s\n' "$line" ;;
    esac
  done
}

# Whether the path $1 is a required file
is_required() {
  printf '%s\n' "$REQUIREMENTS" | grep -Fqx -e "$1 true" -e "$1 false"
}

TAB=$(printf '\t') # split git's output on tabs alone, so spaces in names stay
CHANGED_FILES=$(git -c core.quotePath=false diff --name-status --no-renames "$OLD_COMMIT" "$NEW_COMMIT")
REQUIREMENTS=$(git show "${OLD_COMMIT}:.required")
ALL_FILES=$(git -c core.quotePath=false ls-tree -r --name-only "$NEW_COMMIT")

printf '%s\n' "$CHANGED_FILES" | while IFS="$TAB" read -r status path; do
  path=${path#\"} # git puts a path in quotes when it contains a quote, a backslash, or a control character
  case "$path" in
    */*) ;;
    *) continue ;; # ignore top level changes
  esac

  assignment_requirements=$(requirements_for "${path%%/*}")

  if [ -z "$assignment_requirements" ]; then
    continue
  fi

  required_files=$(echo "$assignment_requirements" | sed 's/true$\|false$//g')

  case "$status" in
    A)
      if ! is_required "$path"; then
        # The added file is not one of the required files
        if echo "$assignment_requirements" | grep -q 'true$'; then
          # The assignment only allows required files to be submitted
          printf "[MarkUs] Error: You are submitting %s but this assignment only requires:\n\n%s\n" "$path" "$required_files"
          exit 1
        else
          printf "[MarkUs] Warning: You are submitting %s but this assignment only requires:\n\n%s\n" "$path" "$required_files"
        fi
      fi
      ;;
    D)
      if is_required "$path"; then
        # The deleted file is one of the required files
        echo "[MarkUs] Warning: You are deleting required file $path."
      fi
      ;;
    M)
      if ! is_required "$path"; then
        # The modified file is not one of the required files
        if echo "$assignment_requirements" | grep -q 'true$'; then
          # The assignment only allows required files to be submitted
          printf "[MarkUs] Warning: You are modifying non-required file %s but this assignment only requires:\n\n%s\n" "$path" "$required_files"
        fi
      fi
      ;;
    *)
      ;;
  esac
done || exit 1

printf '%s\n' "$CHANGED_FILES" | while IFS="$TAB" read -r status path; do
  path=${path#\"}
  printf '%s\n' "${path%%/*}"
done | sort -u | while IFS= read -r folder; do
  requirements_for "$folder"
done | while IFS= read -r line; do
  required_file=${line% *}
  printf '%s\n' "$ALL_FILES" | grep -Fqx -e "$required_file" ||
    echo "[MarkUs] Warning: required file $required_file is missing."
done
