#!/usr/bin/env bash
# Source this file to populate SYNC_TARGETS from the canonical registry.
# An empty requested target selects every registered repository.

load_sync_targets() {
  local registry_path="${1:?usage: load_sync_targets registry_path [owner/repo]}"
  local requested="${2:-}"
  local line registered_repo extra existing
  local -a registered_targets=()
  local -A seen=()

  SYNC_TARGETS=()
  if [ ! -f "$registry_path" ]; then
    echo "::error::Synchronization registry does not exist: $registry_path" >&2
    return 1
  fi

  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="${line#"\${line%%[![:space:]]*}"}"
    line="${line%"\${line##*[![:space:]]}"}"
    [ -z "$line" ] && continue

    registered_repo=""
    extra=""
    read -r registered_repo extra <<< "$line"
    if [ -z "$registered_repo" ] || [ -n "$extra" ]; then
      echo "::error::Each registry entry must contain exactly one owner/repo value: $line" >&2
      return 1
    fi
    if [[ ! "$registered_repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
      echo "::error::Invalid owner/repo registry entry: $registered_repo" >&2
      return 1
    fi
    if [ -n "${seen[$registered_repo]+present}" ]; then
      echo "::error::Duplicate synchronization target: $registered_repo" >&2
      return 1
    fi

    seen["$registered_repo"]=1
    registered_targets+=("$registered_repo")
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
