# Jenkins from files: pipelines in Git, jobs as code, a server you can throw away

`run.sh` builds a Jenkins image with pinned plugins, starts it from Configuration as Code and Job DSL, and works through a pipeline change without anyone opening the web page.

| Step | What it shows |
|---|---|
| 1 | Three jobs exist as soon as Jenkins is up |
| 2 | A push notification is lost until the job has run once; afterwards a push starts it, but never the production job. A masked secret is readable once it is reversed |
| 3 | The linter refuses a broken pipeline, but accepts a credential id that does not exist. The `try` job finds that one |
| 4 | A pipeline change is linted, tried on a branch, then merged. Merging starts nothing. A changed parameter default takes effect one run late |
| 5 | Two different jobs with the same target wait for each other (`lock`) |
| 6 | The controller is deleted and recreated: same jobs, no build history |

## Files

| File | Purpose |
|---|---|
| `Dockerfile`, `plugins.txt` | Jenkins and every plugin, pinned |
| `casc/jenkins.yaml` | Users, build agent, credential ids |
| `casc/jobs.groovy` | The jobs (Job DSL), each pointing at a Jenkinsfile in Git |
| `pipeline/Jenkinsfile` | The pipeline, pushed to a Git server inside the demo |

## Requirements

- Docker with about 2.5 GB of memory to spare, bash and curl
- Access to Docker Hub and the Jenkins update site for the first build
- Port 18090 on 127.0.0.1, or set `PORT`

## Run

```bash
./run.sh          # about 2 to 3 minutes, plus the first download
KEEP=1 ./run.sh   # leave Jenkins running to look around
```

## Expected output

Every check prints `PASS`, and the last line is `All checks passed`. The most interesting part:

```
PASS  tried on the branch: deploy-dev-try #2: SUCCESS
PASS  merging the pipeline starts no run; last run: 2
      pipeline=v2 tag=tag-1 app=app-3 on=worker
      pipeline=v2 tag=tag-2 app=app-3 on=worker
PASS  new pipeline, but still the OLD default on its first run
PASS  the new default arrives one run later
```

## Not for real use

- The passwords and the token are made up and passed as plain environment variables.
- Git runs over `git://` without sign-in, and the push notification needs no token (it can only ask Jenkins to poll). Jenkins requires a token by default; keep it that way.
- One container is both the Git server and the build agent, to keep the example small.

## Clean up

The script removes its containers and network (all named `zlab-jenkins-*`) when it ends, also after an error. The image stays: `docker rmi zlab-jenkins-demo`.
