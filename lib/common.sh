#!/usr/bin/env bash
# Shared helpers for the storage scripts. Meant to be sourced, not executed.

readonly STORAGE_ROOT="storage"
readonly STORAGE_ADMIN="storageadmin"
readonly OWN_DIR="own_files"
readonly SHARED_DIR="shared_with_me"
readonly SHARE_GROUP_PREFIX="share_"

die() {
  echo "ERROR: $*" >&2
  exit 1
}

require_root() {
  [[ "${EUID:-$(id -u)}" -eq 0 ]] || die "This script must be run as root (use sudo)."
}

user_exists() { id -u "$1" >/dev/null 2>&1; }
group_exists() { getent group "$1" >/dev/null 2>&1; }

ensure_group() {
  local group="$1"
  group_exists "$group" || groupadd "$group"
}

# Creates a login-disabled user with a private group of the same name.
ensure_user() {
  local user="$1"
  user_exists "$user" && return 0

  if group_exists "$user"; then
    useradd --create-home --shell /bin/bash --gid "$user" "$user"
  else
    useradd --create-home --shell /bin/bash --user-group "$user"
  fi
  passwd --lock "$user" >/dev/null
}

# Builds the name of the group that controls access to one shared file.
# Group names are limited to 32 characters, so long names are replaced by a
# short hash of the owner/file pair.
share_group_name() {
  local owner="$1" file="$2" name
  name="${SHARE_GROUP_PREFIX}$(printf '%s_%s' "$owner" "$file" | tr -c 'a-zA-Z0-9_' '_')"

  if (( ${#name} > 32 )); then
    name="${SHARE_GROUP_PREFIX}$(printf '%s/%s' "$owner" "$file" | sha256sum | cut -c1-16)"
  fi
  printf '%s' "$name"
}
