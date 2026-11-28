#!/usr/bin/env bash
#
# Builds a small multi-user file-sharing drive on top of plain Unix
# permissions: one admin, three users, a private and a shared folder per user,
# and a few example shares.
#
# Usage: sudo ./setup-storage.sh
#
# The tree is created as ./storage relative to the current directory, and the
# script is idempotent: running it again repairs ownership and permissions.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

readonly USERS=(user1 user2 user3)

require_root

ensure_user "$STORAGE_ADMIN"
for user in "${USERS[@]}"; do
  ensure_user "$user"
done

# Root folder: everyone may list the users, only the admin may change it.
mkdir -p "$STORAGE_ROOT"
chown "$STORAGE_ADMIN:$STORAGE_ADMIN" "$STORAGE_ROOT"
chmod 0755 "$STORAGE_ROOT"

for user in "${USERS[@]}"; do
  home="$STORAGE_ROOT/$user"
  mkdir -p "$home/$OWN_DIR" "$home/$SHARED_DIR"

  # User folder: admin-owned, readable by its user only.
  chown "$STORAGE_ADMIN:$user" "$home"
  chmod 0750 "$home"

  # own_files: the only place where the user may create files.
  chown "$user:$STORAGE_ADMIN" "$home/$OWN_DIR"
  chmod 0770 "$home/$OWN_DIR"

  # shared_with_me: the user can read entries, only the admin can add them.
  chown "$STORAGE_ADMIN:$user" "$home/$SHARED_DIR"
  chmod 0750 "$home/$SHARED_DIR"
done

# Example content: two private files per user (file1..file6).
file_number=1
for user in "${USERS[@]}"; do
  for _ in 1 2; do
    file="$STORAGE_ROOT/$user/$OWN_DIR/file$file_number"
    if [[ ! -e "$file" ]]; then
      printf 'content of file%d\n' "$file_number" > "$file"
      chown "$user:$user" "$file"
      chmod 0600 "$file"
    fi
    file_number=$((file_number + 1))
  done
done

# Example shares.
"$SCRIPT_DIR/share-file.sh" --read-only user1 file1 user2 data_user1
"$SCRIPT_DIR/share-file.sh" --read-only user1 file1 user3 info_from_user1
"$SCRIPT_DIR/share-file.sh" user3 file6 user2 working_document_with_user3

echo "OK: storage drive created in ./$STORAGE_ROOT"
