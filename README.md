# Linux Shared Drive Setup

> A miniature Dropbox-style shared drive built with nothing but Bash and classic Unix permissions.

Three scripts create a multi-user storage tree where every user has a private folder and a
"shared with me" folder, and where files can be shared with other users either read-only or
read-write. There is no daemon and no database: isolation and sharing are enforced entirely by
users, groups, permission bits and hard links.

## How it works

```text
storage/                      storageadmin:storageadmin  rwxr-xr-x
├── user1/                    storageadmin:user1         rwxr-x---
│   ├── own_files/            user1:storageadmin         rwxrwx---
│   │   ├── file1             shared read-only with user2 and user3
│   │   └── file2
│   └── shared_with_me/       storageadmin:user1         rwxr-x---
├── user2/
│   ├── own_files/
│   │   ├── file3
│   │   └── file4
│   └── shared_with_me/
│       ├── data_user1                    -> hard link to user1/own_files/file1
│       └── working_document_with_user3   -> hard link to user3/own_files/file6
└── user3/
    ├── own_files/
    │   ├── file5
    │   └── file6             shared read-write with user2
    └── shared_with_me/
        └── info_from_user1               -> hard link to user1/own_files/file1
```

| Rule | How it is enforced |
| --- | --- |
| Only the admin can add or remove user folders | `storage/` is owned by `storageadmin` and not writable by others |
| Users can see which other users exist, but not their files | `storage/` is world-readable; each user folder is `750` with the user's private group |
| Users can only create files in their own `own_files` | It is the only directory the user has write access to |
| Users cannot plant files in `shared_with_me` | The folder is owned by the admin; the user only has `r-x` through their group |
| A shared file is the *same* file for both users | The recipient's entry is a hard link, so there is one inode and no copy to keep in sync |
| Read-only vs. read-write sharing | Each shared file gets its own group; the recipient joins it and the group bits are `r--` or `rw-` |

## Requirements

- Linux with Bash 4+ and the standard `shadow-utils`/`passwd` tools (`useradd`, `groupadd`, `usermod`)
- Root privileges, since the scripts create system users and groups
- A filesystem that supports hard links and Unix ownership (ext4, xfs, btrfs, ...)

Because the scripts create real users on the machine, a VM or container is the most convenient
place to try them.

## Usage

```bash
# Create the users, the storage tree, six example files and three example shares
sudo ./setup-storage.sh

# Share user2's file3 with user3, who will see it as "file7" and may edit it
sudo ./share-file.sh user2 file3 user3 file7

# Share read-only instead
sudo ./share-file.sh --read-only user2 file4 user1 notes_from_user2

# Remove the tree, the users and the share groups again
sudo ./teardown-storage.sh
```

All scripts work relative to the current directory and create `./storage` there.
`setup-storage.sh` and `share-file.sh` are idempotent, so running them twice is harmless.

### Trying it out

```bash
sudo -u user3 bash -c 'echo "edited by user3" > storage/user3/own_files/file6'
sudo -u user2 cat storage/user2/shared_with_me/working_document_with_user3   # edited by user3

sudo -u user2 bash -c 'echo "nope" > storage/user2/shared_with_me/data_user1'  # Permission denied
sudo -u user2 ls storage/user1/own_files                                       # Permission denied
```

## Project structure

```text
.
├── setup-storage.sh      # users, folder tree, example files and shares
├── share-file.sh         # share one file with one user (read-write or read-only)
├── teardown-storage.sh   # undo everything
└── lib/
    └── common.sh         # constants and helpers shared by the scripts
```

## Limitations

- A file has a single group, so all recipients of one file get the same access level. Sharing a
  file read-write upgrades it for everyone it was already shared with. POSIX ACLs (`setfacl`)
  would lift this restriction.
- New group memberships only apply to sessions started after the share was created.
- Hard links cannot cross filesystems, and tools that save by "write a new file, then rename"
  replace the inode and silently break the link. Editing in place (`>>`, `nano`, `vim` with
  `backupcopy=yes`) keeps it intact.
- There is no "unshare" command yet.
