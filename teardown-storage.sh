#!/usr/bin/env bash
#
# Removes everything setup-storage.sh and share-file.sh created: the ./storage
# tree, the demo users and the per-file share groups.
#
# Usage: sudo ./teardown-storage.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

require_root

if [[ -d "$STORAGE_ROOT" ]]; then
  rm -rf -- "$STORAGE_ROOT"
fi

for user in user1 user2 user3 "$STORAGE_ADMIN"; do
  if user_exists "$user"; then
    userdel --remove "$user" 2>/dev/null || userdel "$user"
  fi
done

while read -r group; do
  groupdel "$group"
done < <(getent group | cut -d: -f1 | grep "^${SHARE_GROUP_PREFIX}" || true)

echo "OK: storage drive removed"
