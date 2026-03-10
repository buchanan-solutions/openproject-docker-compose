
How to set up Cron on Ubuntu machine:

```bash
0 0,8,16 * * * /opt/coremfg/internal/openproject/backup_simple.sh >> /var/log/openproject_backup.log 2>&1
```


### Backup bind-mounted volume using rsync

To copy a folder using `rsync` while preserving all permissions, ownership, timestamps, and extended attributes, you can use this command:

```bash
rsync -aAXH --numeric-ids /path/to/folder/ /path/to/copy/
```

Explanation of flags:

* `-a` → archive mode (recursive + preserves permissions, timestamps, symlinks, etc.)
* `-A` → preserves ACLs (access control lists)
* `-X` → preserves extended attributes (like SELinux labels)
* `--progress` → optional, shows copy progress
* Trailing `/` on the source ensures the **contents** of the folder are copied rather than the folder itself.

**Example:**

```bash
rsync -aAXH --numeric-ids /opt/coremfg/internal/openproject/pgdata/ /opt/coremfg/internal/openproject/pgdata_backup/
```
