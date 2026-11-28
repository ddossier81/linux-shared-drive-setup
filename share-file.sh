#!/usr/bin/env bash
#
# Shares a file from one user's own_files folder with another user. The file
# shows up in the recipient's shared_with_me folder under a name of their
# choice, and both names point at the same data (hard link), so changes are
# visible to both sides immediately.
#
# Usage: sudo ./share-file.sh [--read-only] <owner> <file> <recipient> <link-name>
#
# Run it from the directory that contains ./storage.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

usage() {
  cat >&2 <<USAGE
Usage: sudo $0 [--read-only] <owner> <file> <recipient> <link-name>

  owner       user who owns the file
  file        name of a file in the owner's $OWN_DIR folder
  recipient   user who gets access
  link-name   name of the file in the recipient's $SHARED_DIR folder

Options:
  -r, --read-only   recipient may read the file but not change it
  -h, --help        show this help

Example:
  sudo $0 user2 file3 user3 file7
USAGE
}

mode="rw"
case "${1:-}" in
  -r|--read-only) mode="ro"; shift ;;
  -h|--help) usage; exit 0 ;;
esac

if [[ $# -ne 4 ]]; then
  usage
  exit 2
fi

owner="$1"
file_name="$2"
recipient="$3"
link_name="$4"

require_root

[[ "$file_name" != */* ]] || die "File name must not contain '/': $file_name"
[[ "$link_name" != */* ]] || die "Link name must not contain '/': $link_name"
[[ "$owner" != "$recipient" ]] || die "Owner and recipient must be different users."
user_exists "$owner" || die "User does not exist: $owner"
user_exists "$recipient" || die "User does not exist: $recipient"
[[ -d "$STORAGE_ROOT" ]] || die "Folder '$STORAGE_ROOT' not found in the current directory."

source_file="$STORAGE_ROOT/$owner/$OWN_DIR/$file_name"
target_dir="$STORAGE_ROOT/$recipient/$SHARED_DIR"
target_file="$target_dir/$link_name"

[[ -f "$source_file" && ! -L "$source_file" ]] || die "Source file not found: $source_file"
[[ -d "$target_dir" ]] || die "Recipient folder not found: $target_dir"
[[ "$(stat -c '%U' "$source_file")" == "$owner" ]] || die "$source_file is not owned by $owner"

if [[ -e "$target_file" && ! "$source_file" -ef "$target_file" ]]; then
  die "A different file already exists at $target_file"
fi

# Access is granted through a dedicated group per shared file: the file's
# group permission bits decide between read-only and read-write.
share_group="$(share_group_name "$owner" "$file_name")"
ensure_group "$share_group"
usermod --append --groups "$share_group" "$recipient"

chgrp "$share_group" "$source_file"
if [[ "$mode" == "ro" ]]; then
  # Never downgrade a file that is already shared read-write.
  current_mode="$(stat -c '%a' "$source_file")"
  [[ "$current_mode" == "660" ]] || chmod 0640 "$source_file"
else
  chmod 0660 "$source_file"
fi

[[ -e "$target_file" ]] || ln "$source_file" "$target_file"

echo "OK: $owner/$file_name shared with $recipient as $link_name ($mode)"
