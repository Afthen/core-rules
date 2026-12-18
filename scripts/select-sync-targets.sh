#!/usr/bin/env bash
# Source this file to populate SYNC_TARGETS and validate each target's canonical task reference.
# An empty requested target selects every registered repository.

declare -A SYNC_TASK_IDS=()
declare -A SYNC_TASK_REFERENCES=()

load_sync_targets() {
  local registry_path="${1:?usage: load_sync_targets registry_path [owner/repo]}"
  local requested="${2:-}"
  local line registered_repo task_id task_reference extra existing
  local -a registered_targets=()
  local -A seen=()

  SYNC_TARGETS=()
  SYNC_TASK_IDS=()
  SYNC_TASK_REFERENCES=()
  if [ ! -f "$registry_path" ]; then
    echo "::error::Synchronization registry does not exist: $registry_path" >&2
    return 1
  fi

  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line=$(printf '%s' "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    [ -z "$line" ] && continue

    registered_repo=""
    task_id=""
    task_reference=""
    extra=""
    read -r registered_repo task_id task_reference extra <<< "$line"
    if [ -z "$registered_repo" ] || [ -n "$extra" ] || [ -z "$task_id" ] || [ -z "$task_reference" ]; then
      echo "::error::Each registry entry must contain owner/repo, taskId, and taskReference: $line" >&2
      return 1
    fi
    if [[ ! "$registered_repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
      echo "::error::Invalid owner/repo registry entry: $registered_repo" >&2
      return 1
    fi
    if [[ "$task_id" =~ ^issue-([0-9]+)$ ]]; then
      if [ "$task_reference" != "issue-${BASH_REMATCH[1]}" ]; then
        echo "::error::Local taskId and taskReference must identify the same issue: $line" >&2
        return 1
      fi
    elif [[ "$task_id" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+:[0-9]+$ ]]; then
      if [ "$task_reference" != "$task_id" ]; then
        echo "::error::External taskId and taskReference must match exactly: $line" >&2
        return 1
      fi
    else
      echo "::error::Invalid canonical taskId in sync registry: $task_id" >&2
      return 1
    fi
    if [ -n "${seen[$registered_repo]+present}" ]; then
      echo "::error::Duplicate synchronization target: $registered_repo" >&2
      return 1
    fi

    seen["$registered_repo"]=1
    registered_targets+=("$registered_repo")
    SYNC_TASK_IDS["$registered_repo"]="$task_id"
    SYNC_TASK_REFERENCES["$registered_repo"]="$task_reference"
  done < "$registry_path"

  if [ "${#registered_targets[@]}" -eq 0 ]; then
    echo "::error::No synchronization targets are registered." >&2
    return 1
  fi

  if [ -n "$requested" ]; then
    if [[ ! "$requested" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
      echo "::error::target_repo must be a single owner/repo value." >&2
      return 1
    fi
    for existing in "${registered_targets[@]}"; do
      if [ "$existing" = "$requested" ]; then
        SYNC_TARGETS=("$requested")
        return 0
      fi
    done
    echo "::error::target_repo is not registered for synchronization: $requested" >&2
    return 1
  fi

  SYNC_TARGETS=("${registered_targets[@]}")
}
