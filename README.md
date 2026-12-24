# Blog examples

Runnable examples for the posts on [alexhu.dev](https://alexhu.dev/). Each folder has a `run.sh` that starts throwaway Docker containers with made-up data, shows the point of the post, and removes everything again.

| Example | Post |
|---|---|
| [mysql-delayed-replica](mysql-delayed-replica/) | [Getting a Dropped Table Back from a Delayed Replica](https://alexhu.dev/posts/mysql-delayed-replica/) |
| [mysql-gr-rolling-upgrade](mysql-gr-rolling-upgrade/) | [Rolling Upgrades of MySQL Group Replication](https://alexhu.dev/posts/mysql-gr-rolling-upgrade/) |
| [mysql-gr-channel-cdc](mysql-gr-channel-cdc/) | [Feeding a MySQL 5.7 Database without GTIDs into Group Replication and CDC](https://alexhu.dev/posts/mysql-gr-channel-cdc/) |
| [mailpit-for-dev-and-test](mailpit-for-dev-and-test/) | [Keep Test Environments from Emailing Real People](https://alexhu.dev/posts/mailpit-for-dev-and-test/) |
| [encrypting-backups-with-age](encrypting-backups-with-age/) | [Encrypting Backups with age](https://alexhu.dev/posts/encrypting-backups-with-age/) |
| [sonicwall-tz-in-grafana](sonicwall-tz-in-grafana/) | [Putting a SonicWall TZ Firewall into Grafana](https://alexhu.dev/posts/sonicwall-tz-in-grafana/) |
| [sql-review-with-archery](sql-review-with-archery/) | [SQL Review with Archery](https://alexhu.dev/posts/sql-review-with-archery/) |
| [alerts-for-things-that-stop](alerts-for-things-that-stop/) | [Things That Stop Don't Raise an Alert](https://alexhu.dev/posts/alerts-for-things-that-stop/) |
| [collecting-logs-with-alloy](collecting-logs-with-alloy/) | [Collecting Logs with Alloy](https://alexhu.dev/posts/collecting-logs-with-alloy/) |
| [esxi-or-proxmox](esxi-or-proxmox/) | [ESXi or Proxmox for a Small Server Room](https://alexhu.dev/posts/esxi-or-proxmox/) |
| [proxmox-backup-server-or-veeam](proxmox-backup-server-or-veeam/) | [Backing Up VMs: Proxmox Backup Server or Veeam](https://alexhu.dev/posts/proxmox-backup-server-or-veeam/) |
| [s3-object-lock-for-backups](s3-object-lock-for-backups/) | [Off-site Backups Nobody Can Delete](https://alexhu.dev/posts/s3-object-lock-for-backups/) |
| [gitea-or-gitlab](gitea-or-gitlab/) | [Self-Hosted Git for a Small Team: Gitea or GitLab](https://alexhu.dev/posts/gitea-or-gitlab/) |
| [k3s-for-a-small-team](k3s-for-a-small-team/) | [k3s on a Few VMs: Start With Which Machine Will Fail](https://alexhu.dev/posts/k3s-for-a-small-team/) |
| [k3s-storage-longhorn-or-nfs](k3s-storage-longhorn-or-nfs/) | [Storage in k3s: Longhorn, NFS or the Local Disk?](https://alexhu.dev/posts/k3s-storage-longhorn-or-nfs/) |
| [dependency-inversion-and-cycles](dependency-inversion-and-cycles/) | [Breaking Circular Dependencies: Move Things First, Invert Second](https://alexhu.dev/posts/dependency-inversion-and-cycles/) |
| [mysqldump-mysql-shell-or-xtrabackup](mysqldump-mysql-shell-or-xtrabackup/) | [mysqldump, MySQL Shell or XtraBackup](https://alexhu.dev/posts/mysqldump-mysql-shell-or-xtrabackup/) |

You need Docker, and Compose v2 for some of them. See the README in each folder for memory, images and expected output.

These are demos. The passwords are fake and the settings are kept short, so don't deploy them as they are.
