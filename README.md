# Blog examples

Runnable examples for the posts on [alexhu.dev](https://alexhu.dev/). Each folder has a script, nearly always `run.sh`, that starts throwaway Docker containers with made-up data, shows the point of the post, and removes everything again. The README in the folder says what to run and what it needs.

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
| [api-credentials-two-ways](api-credentials-two-ways/) | [API Credentials for Programs: Two Ways to Build Them](https://alexhu.dev/posts/api-credentials-two-ways/) |
| [spring-events-with-a-database-log](spring-events-with-a-database-log/) | [Spring Events That Don't Get Lost: Add a Database Table](https://alexhu.dev/posts/spring-events-with-a-database-log/) |
| [scheduled-jobs-on-several-nodes](scheduled-jobs-on-several-nodes/) | [Scheduled Jobs Run Once per Node](https://alexhu.dev/posts/scheduled-jobs-on-several-nodes/) |
| [lightweight-scheduling-with-quartz](lightweight-scheduling-with-quartz/) | [Lightweight Job Scheduling with Quartz](https://alexhu.dev/posts/lightweight-scheduling-with-quartz/) |
| [jenkins-pipelines-in-git](jenkins-pipelines-in-git/) | [Jenkins Pipelines in Git: A Push Takes Effect at Once. Now What?](https://alexhu.dev/posts/jenkins-pipelines-in-git/) |
| [nexus-for-maven-and-npm-builds](nexus-for-maven-and-npm-builds/) | [A Nexus Proxy for Maven and npm Builds: What It Speeds Up and What It Doesn't](https://alexhu.dev/posts/nexus-for-maven-and-npm-builds/) |
| [container-registry-in-ci-cd](container-registry-in-ci-cd/) | [What a Container Registry Is Worth in CI/CD: Tags Move, Digests Don't](https://alexhu.dev/posts/container-registry-in-ci-cd/) |
| [keepalived-and-nginx-entry](keepalived-and-nginx-entry/) | [keepalived and nginx: One Entry Node Dies, How Long Do Users Wait?](https://alexhu.dev/posts/keepalived-and-nginx-entry/) |
| [seaweedfs-hot-standby-and-offsite](seaweedfs-hot-standby-and-offsite/) | [SeaweedFS Hot Standby and Off-site Copies: Sync Is Not Backup](https://alexhu.dev/posts/seaweedfs-hot-standby-and-offsite/) |
| [seaweedfs-fuse-mount](seaweedfs-fuse-mount/) | [Mounting Object Storage as a Directory: What weed mount Can and Cannot Do](https://alexhu.dev/posts/seaweedfs-fuse-mount/) |
| [modular-monolith-layers](modular-monolith-layers/) | [Layers in a Modular Monolith: A Dozen Modules, One Program](https://alexhu.dev/posts/modular-monolith-layers/) |
| [one-codebase-many-customers](one-codebase-many-customers/) | [One Codebase, Many Customers: Give Each Kind of Difference Its Place](https://alexhu.dev/posts/one-codebase-many-customers/) |
| [agent-lock-and-tokens](agent-lock-and-tokens/) | [OpenClaw Is Fun. Someone Still Has to Read the Code](https://alexhu.dev/posts/openclaw-and-the-code/) |
| [ai-ops-guardrails](ai-ops-guardrails/) | [Before AI Touches Your Servers, Draw the Lines](https://alexhu.dev/posts/guardrails-for-ai-ops/) |
| [ai-ops-with-ansible](ai-ops-with-ansible/) | [Before AI Touches Your Servers, Draw the Lines](https://alexhu.dev/posts/guardrails-for-ai-ops/) |
| [cdc-reconcile](cdc-reconcile/) | [CDC Has Caught Up. Is the Data the Same?](https://alexhu.dev/posts/cdc-reconcile-and-resume/) |
| [nginx-stale-container-ip](nginx-stale-container-ip/) | [A Container Was Recreated, and nginx Sent the Requests to Somebody Else](https://alexhu.dev/posts/nginx-stale-container-ip/) |
| [vite-build-version](vite-build-version/) | [Give Every Frontend Build a Version, but Keep It out of the Code](https://alexhu.dev/posts/frontend-build-version/) |
| [qcow2-overlay-disks](qcow2-overlay-disks/) | [One System Image, Several Virtual Machines: Working with qcow2](https://alexhu.dev/posts/qcow2-overlay-disks/) |
| [debounce-outlives-component](debounce-outlives-component/) | [The Component Is Gone, but Its Debounce Timer Isn't](https://alexhu.dev/posts/debounce-outlives-component/) |
| [date-only-strings](date-only-strings/) | [Picked the 15th, Got the 14th: The Time Zone Trap in Date Strings](https://alexhu.dev/posts/date-only-strings/) |
| [connector-j-charset](connector-j-charset/) | [After Upgrading the MySQL Driver, Some Characters Would No Longer Save](https://alexhu.dev/posts/connector-j-charset/) |
| [sysbench-tls-default](sysbench-tls-default/) | [SSL Is Off, but sysbench Insists on It](https://alexhu.dev/posts/sysbench-tls-default/) |
| [transactional-self-call](transactional-self-call/) | [@Transactional Was There, and Half the Data Was Saved Anyway](https://alexhu.dev/posts/transactional-self-call/) |
| [backend-standards](backend-standards/) | [Backend Coding Standards: It All Looked Right, and Three Rules Were Wrong](https://alexhu.dev/posts/backend-standards/) |
| [release-standards](release-standards/) | [Release Standards: Was It the Accepted Version That Went Out?](https://alexhu.dev/posts/release-standards/) |
| [testing-standards](testing-standards/) | [Testing Standards: Four Mistakes, and the Tests Found None of Them](https://alexhu.dev/posts/testing-standards/) |
| [stateless-hmac-codes](stateless-hmac-codes/) | [Do Verification Codes Need to Be Stored?](https://alexhu.dev/posts/stateless-hmac-codes/) |
| [async-context](async-context/) | [With InheritableThreadLocal, the Background Task Got the Wrong User](https://alexhu.dev/posts/async-context/) |
| [java-25-virtual-threads](java-25-virtual-threads/) | [Java 25 Is Here. Are Virtual Threads Ready Now?](https://alexhu.dev/posts/java-25-virtual-threads/) |
| [logrotate-lost-lines](logrotate-lost-lines/) | [Where Do the Lines Go When Logs Are Rotated?](https://alexhu.dev/posts/logrotate-lost-lines/) |
| [letsencrypt-renewal](letsencrypt-renewal/) | [Let's Encrypt: Getting a Certificate Is Easy, Renewing Is the Hard Part](https://alexhu.dev/posts/letsencrypt-renewal/) |
| [jar-conflict](jar-conflict/) | [The Class Is There, but Its Method Isn't](https://alexhu.dev/posts/jar-conflict/) |
| [pdf-missing-characters](pdf-missing-characters/) | [The PDF Was Exported, but the Emoji Are Gone](https://alexhu.dev/posts/pdf-missing-characters/) |
| [pdf-report-layout](pdf-report-layout/) | [PDF Report Standards: Let a Script Look Before Your Customer Does](https://alexhu.dev/posts/pdf-report-standards/) |
| [design-patterns/today](design-patterns/today/) | [Design Patterns (1): Which Patterns Still Matter Today?](https://alexhu.dev/posts/design-patterns-today/) |
| [design-patterns/branches](design-patterns/branches/) | [Design Patterns (2): More and More Branches? Strategy, State or Template Method](https://alexhu.dev/posts/design-patterns-branches/) |
| [design-patterns/layers](design-patterns/layers/) | [Design Patterns (3): Decorator and Proxy Add a Layer Without Touching the Code](https://alexhu.dev/posts/design-patterns-layers/) |
| [design-patterns/creating](design-patterns/creating/) | [Design Patterns (4): Creating Objects With Factory, Builder and Prototype](https://alexhu.dev/posts/design-patterns-creating/) |
| [design-patterns/only-one](design-patterns/only-one/) | [Design Patterns (5): Only One of It? Singleton, and What to Use Instead](https://alexhu.dev/posts/design-patterns-only-one/) |
| [design-patterns/boundaries](design-patterns/boundaries/) | [Design Patterns (6): Adapter, Facade and Bridge Keep Other People’s Interfaces Out](https://alexhu.dev/posts/design-patterns-boundaries/) |
| [design-patterns/requests](design-patterns/requests/) | [Design Patterns (7): Pass It On, Queue It, Undo It With Chain, Command and Memento](https://alexhu.dev/posts/design-patterns-requests/) |
| [design-patterns/events](design-patterns/events/) | [Design Patterns (8): Something Changed, Who Needs to Know? Observer and Mediator](https://alexhu.dev/posts/design-patterns-events/) |
| [design-patterns/trees](design-patterns/trees/) | [Design Patterns (9): One Tree, Several Ways Through It, and the Last Five Patterns](https://alexhu.dev/posts/design-patterns-trees/) |
| [late-search-results](late-search-results/) | [The First Search Came Back Last, and Its Results Stayed](https://alexhu.dev/posts/late-search-results/) |
| [editing-a-copy](editing-a-copy/) | [You Pressed Cancel, and the List Changed Anyway](https://alexhu.dev/posts/editing-a-copy/) |
| [numbers-in-the-browser](numbers-in-the-browser/) | [The Number Was Right Until It Reached the Browser](https://alexhu.dev/posts/numbers-in-the-browser/) |
| [list-keys](list-keys/) | [Delete the First Row, and the Notes Belong to the Wrong People](https://alexhu.dev/posts/list-keys/) |
| [frontend-standards](frontend-standards/) | [Frontend Standards: What the Document Says and What Actually Stops You](https://alexhu.dev/posts/frontend-standards/) |
| [save-every-section](save-every-section/) | [It Said Saved, but Half of It Was Missing](https://alexhu.dev/posts/save-every-section/) |
| [rules-that-never-ran](rules-that-never-ran/) | [The Tests Passed, and the Validation Rule Never Ran](https://alexhu.dev/posts/rules-that-never-ran/) |
| [lost-update](lost-update/) | [It Was in a Transaction, and One Sale Still Went Missing](https://alexhu.dev/posts/lost-update/) |
| [set-e-surprises](set-e-surprises/) | [set -e Stops When It Shouldn't, and Carries On When It Should Stop](https://alexhu.dev/posts/set-e-surprises/) |
| [docker-stop-ten-seconds](docker-stop-ten-seconds/) | [docker stop Always Takes Ten Seconds](https://alexhu.dev/posts/docker-stop-ten-seconds/) |
| [index-not-used](index-not-used/) | [There Is an Index, and It Still Reads the Whole Table](https://alexhu.dev/posts/index-not-used/) |
| [averages-hide-slow-requests](averages-hide-slow-requests/) | [150 ms on Average, and Users Are Waiting Five Seconds](https://alexhu.dev/posts/averages-hide-slow-requests/) |
| [disk-full-no-files](disk-full-no-files/) | [The Disk Is Full, and You Can't Find What Fills It](https://alexhu.dev/posts/disk-full-no-files/) |
| [revert-a-merge](revert-a-merge/) | [You Reverted a Merge, and Now It Won't Merge Again](https://alexhu.dev/posts/revert-a-merge/) |
| [logged-out-token-still-works](logged-out-token-still-works/) | [Logged Out, and the Token Still Works](https://alexhu.dev/posts/logged-out-token-still-works/) |
| [ssh-cancelled-still-running](ssh-cancelled-still-running/) | [You Cancelled the SSH Command, and the Server Is Still Running It](https://alexhu.dev/posts/ssh-cancelled-still-running/) |
| [alter-table-waits](alter-table-waits/) | [Just Adding a Column, and Nobody Can Read the Table](https://alexhu.dev/posts/alter-table-waits/) |
| [retry-made-two-orders](retry-made-two-orders/) | [One Retry After a Timeout, and Now There Are Two Orders](https://alexhu.dev/posts/retry-made-two-orders/) |
| [secret-in-an-image-layer](secret-in-an-image-layer/) | [The Secret Is Deleted, but It's Still in the Image](https://alexhu.dev/posts/secret-in-an-image-layer/) |
| [postgres-index-types](postgres-index-types/) | [Every Column Has an Index, and It Still Reads the Whole Table](https://alexhu.dev/posts/postgres-index-types/) |
| [varchar-50-or-255](varchar-50-or-255/) | [VARCHAR(50) or VARCHAR(255): What Is the Difference?](https://alexhu.dev/posts/varchar-50-or-255/) |
| [one-trace-id](one-trace-id/) | [A User Reports an Error. Which Log Lines Are Theirs?](https://alexhu.dev/posts/one-trace-id/) |
| [hidden-menu-open-api](hidden-menu-open-api/) | [The Menu Is Hidden, but the API Is Open](https://alexhu.dev/posts/hidden-menu-open-api/) |
| [row-filter-in-every-query](row-filter-in-every-query/) | [A Filter Added to Every Query, and the Ones It Misses](https://alexhu.dev/posts/row-filter-in-every-query/) |
| [json-type-not-registered](json-type-not-registered/) | [A New Type That Can Be Saved, but Not Read Back](https://alexhu.dev/posts/json-type-not-registered/) |
| [memory-keeps-growing](memory-keeps-growing/) | [Memory Keeps Growing. Is It a Leak?](https://alexhu.dev/posts/memory-keeps-growing/) |
| [who-changed-this-field](who-changed-this-field/) | [Who Changed This Field?](https://alexhu.dev/posts/who-changed-this-field/) |
| [annotation-that-never-checked](annotation-that-never-checked/) | [It Says @NotBlank, and the Blank Name Was Saved Anyway](https://alexhu.dev/posts/annotation-that-never-checked/) |
| [cached-object-after-an-upgrade](cached-object-after-an-upgrade/) | [One New Field, and Nothing in the Cache Can Be Read](https://alexhu.dev/posts/cached-object-after-an-upgrade/) |
| [same-sql-other-database](same-sql-other-database/) | [The Same SQL Gives a Different Answer in PostgreSQL](https://alexhu.dev/posts/same-sql-other-database/) |
| [one-row-per-parameter](one-row-per-parameter/) | [One Row per Parameter: Easy to Store, and Then?](https://alexhu.dev/posts/one-row-per-parameter/) |
| [specs-before-code](specs-before-code/) | [Specs First, Then Code: Most of a Year with OpenSpec](https://alexhu.dev/posts/specs-before-code/) |
| [frontend-backend-contract](frontend-backend-contract/) | [Testing Across Frontend and Backend (1): Both Sides Pass, the Page Says NaN](https://alexhu.dev/posts/testing-1-who-tests-what/) |
| [unit-test-layers](unit-test-layers/) | [Testing Across Frontend and Backend (2): Three Layers of Unit Tests, Each Minding Its Own Business](https://alexhu.dev/posts/testing-2-unit-test-layers/) |
| [architecture-tests-that-check](architecture-tests-that-check/) | [Testing Across Frontend and Backend (3): The Boundary Test Was Always Green, Because It Checked Nothing](https://alexhu.dev/posts/testing-3-module-boundaries/) |
| [who-was-on-the-server](who-was-on-the-server/) | [Who Was on This Server Last Night? What JumpServer Solves for a Small Team](https://alexhu.dev/posts/jumpserver-for-a-small-team/) |
| [integration-tests-real-mysql](integration-tests-real-mysql/) | [Testing Across Frontend and Backend (4): A Fake Database Always Agrees, So Test SQL on a Real MySQL](https://alexhu.dev/posts/testing-4-integration-tests/) |
| [api-tests-in-the-repo](api-tests-in-the-repo/) | [Testing Across Frontend and Backend (5): Keep API Tests With the Code, and Reads Apart From Writes](https://alexhu.dev/posts/testing-5-api-tests/) |
| [browser-tests-mock-and-live](browser-tests-mock-and-live/) | [Testing Across Frontend and Backend (6): Browser Tests in Two Sets, With a Fake Backend and With the Real One](https://alexhu.dev/posts/testing-6-browser-tests/) |
| [sonarqube-quality-gate](sonarqube-quality-gate/) | [A SonarQube Quality Gate for Frontend and Backend, and What Green Really Means](https://alexhu.dev/posts/sonarqube-quality-gate/) |
| [ansible-one-server-differs](ansible-one-server-differs/) | [Managing Servers with Ansible (1): Three Identical Servers, and One Is Different](https://alexhu.dev/posts/ansible-one-server-differs/) |
| [ansible-green-but-wrong](ansible-green-but-wrong/) | [Managing Servers with Ansible (2): All Green, and Still Wrong](https://alexhu.dev/posts/ansible-green-but-wrong/) |
| [ansible-rolling-updates](ansible-rolling-updates/) | [Managing Servers with Ansible (3): Update and Reboot Three Servers, and Nobody Notices](https://alexhu.dev/posts/ansible-rolling-updates/) |
| [code-gets-messier](code-gets-messier/) | [Why Code Keeps Getting Messier](https://alexhu.dev/posts/code-gets-messier/) |
| [spring-boot-layers](spring-boot-layers/) | [Layers in a Spring Boot Backend: Who May Call Whom](https://alexhu.dev/posts/spring-boot-layers/) |
| [weekly-delivery-loop](weekly-delivery-loop/) | [A Release Every Week from Two-Week Iterations](https://alexhu.dev/posts/weekly-delivery-loop/) |
| [review-duplicate-import](review-duplicate-import/) | [Engineering Leadership (6): Which Review Comments Should Block a Merge?](https://alexhu.dev/posts/leadership-review/) |

You need Docker, and Compose v2 for some of them. See the README in each folder for memory, images and expected output.

These are demos. The passwords are fake and the settings are kept short, so don't deploy them as they are.
