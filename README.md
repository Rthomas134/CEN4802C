# cen4802 &mdash; Task Tracker

**Author:** Raquel Thomas

## What this is

A small Java web application built for CEN4802 to practice a version-control
workflow (branching, pull requests, diffs, merges) throughout the semester.

Task Tracker is a simple to-do list you use from your web browser. You can:

- add a task by typing a description and clicking **Add**
- mark a task as complete, which crosses it out and moves it out of the
  active count
- see a running count of how many tasks are active vs. completed

The server rejects blank/whitespace-only descriptions rather than silently
adding an empty task, so there's real logic happening on every request, not
just a static page being served.

## How it's built

The app is plain Java with **no external dependencies or frameworks** &mdash;
it uses `com.sun.net.httpserver.HttpServer`, which ships with the JDK. That
keeps the project simple, while still leaving room to add a build tool,
tests, containerization, etc.

Source lives under the standard Maven layout, `src/main/java/`:

- `Task.java` &mdash; a single to-do item (id, description, priority, done
  flag)
- `TaskStore.java` &mdash; in-memory storage plus the app's logic: assigning
  ids, validating input, parsing/sorting by priority, marking tasks done,
  and counting active/completed tasks
- `TaskTrackerServer.java` &mdash; the HTTP server: routes requests, parses
  submitted form data, and renders the HTML page
- `Main.java` &mdash; entry point; starts the server on port 8080

As of this assignment, the project builds with **Maven** (`pom.xml`), which
turns "compile every file, then hand-craft a runnable jar" into one
repeatable command.

## Building it

Requires a JDK (17+) and Maven on your PATH.

```
mvn clean package
```

This compiles the sources, runs packaging, and produces a runnable jar at:

```
target/task-tracker-1.0.jar
```

`pom.xml` configures `maven-jar-plugin` to stamp a `Main-Class: Main` entry
into the jar's manifest, so the jar can be launched directly &mdash; no
IDE and no need to pass the class name on the command line.

## Running it

From the command line, launch the packaged artifact (not the IDE):

```
java -jar target/task-tracker-1.0.jar
```

Then open a browser to **http://localhost:8080/**.

The app stores tasks in memory only, so the list resets every time the
server restarts.

### Rebuilding after a source change

Maven doesn't track partial edits automatically re-run for you, but a
rebuild is still a single command. After changing any file under
`src/main/java/`, just re-run:

```
mvn clean package
```

`clean` removes the old `target/` directory (including the previous jar)
first, so `java -jar target/task-tracker-1.0.jar` afterward is guaranteed
to be running the newly compiled code, not a stale artifact left over from
an earlier build.

## Automated tests

Unit tests live under `src/test/java/`, using **JUnit 5 (Jupiter)**:

- `TaskPriorityTest.java` &mdash; tests `Task.Priority.fromString()`, which
  parses the raw priority string submitted from the web form. Covers
  recognized values (case-insensitively), a null value, and unrecognized
  values, all of which are expected to fall back to `MEDIUM` rather than
  throwing. Also covers `label()` and `cssClass()`.
- `TaskStoreTest.java` &mdash; tests `TaskStore`'s actual business logic:
  rejecting blank/null descriptions on add, trimming whitespace, defaulting
  an unrecognized/missing priority to `MEDIUM`, completing a task by id
  (including the "id doesn't exist" case), the active/completed counts, and
  that `getAllTasksByPriority()` actually sorts High &rarr; Medium &rarr;
  Low rather than just returning insertion order.
- `TaskStoreLoggingTest.java` / `AppLoggingTest.java` &mdash; logging
  behaviour (see "Application logging" below).

Run just the tests:

```
mvn test
```

Test reports are written to `target/surefire-reports/` (not committed --
it's build output, like the rest of `target/`).

Because Maven's build lifecycle runs `test` before `package`, running
`mvn clean package` (see "Building it" above) automatically runs the full
test suite first and **fails the build** if any test fails, without a jar
ever being produced from code that didn't pass its tests.


## Running with Docker

Build the application first (produces `target/task-tracker-1.0.jar`):

    mvn clean package

Build the Docker image:

    docker build -t task-tracker .

Run the container:

    docker run -d -p 8080:8080 --name task-tracker task-tracker

Then open http://localhost:8080 in your browser.

## Application logging

The app logs with **java.util.logging (JUL)**, the logging framework built
into the JDK, so the project still has no runtime dependencies.

| File | Role |
|---|---|
| `src/main/resources/logging.properties` | Handlers, levels, output format, log file location |
| `src/main/java/AppLogging.java` | Loads the config at startup; applies the `LOG_LEVEL` override |
| `TaskTrackerServer`, `TaskStore`, `Main` | Log the actual application events |

### Where the logs go

- **Console (stdout/stderr):** what `docker logs` and `kubectl logs` read.
- **File:** `logs/task-tracker.0.log` (relative to where the app is started).
  Rotates at 5 MB and keeps 5 files (`.0` is the newest). Appends across
  restarts. The `logs/` folder is git-ignored.

Each entry is one line: timestamp, level, logger, message. Exceptions add
their stack trace on the lines below.

```
2026-10-19 20:09:13.474 INFO    [tasktracker.store] Task added: id=1 priority=HIGH description="Buy milk" (1 active)
2026-10-19 20:09:13.475 INFO    [tasktracker.http] req-2 POST /add -> 303 in 7 ms from 127.0.0.1
2026-10-19 20:09:13.517 WARNING [tasktracker.store] Delete failed: no task with id=99 (2 tasks in store)
2026-10-19 20:09:13.532 SEVERE  [tasktracker.http] req-8 POST /add from 127.0.0.1 failed with IllegalArgumentException: ...
```

### Levels used

| Level | Used for |
|---|---|
| `SEVERE` | A request failed with an unexpected exception (HTTP 500), or the server could not start |
| `WARNING` | Bad input or a request that could not be honored: blank description, unknown/malformed id, unrecognized priority, 404/405 |
| `INFO` | Normal events: every request (method, path, status, time, client), task added/completed/deleted, startup/shutdown |
| `CONFIG` | Startup configuration details |
| `FINE` | Debug detail: submitted form fields, user agent, page render size, repeat completions |

### Changing how much is logged

No rebuild needed: set `LOG_LEVEL` (or `-Dlog.level=`). `DEBUG`, `WARN` and
`ERROR` are accepted as aliases for `FINE`, `WARNING` and `SEVERE`.

```bash
LOG_LEVEL=FINE    java -jar target/task-tracker-1.0.jar   # Git Bash / Linux / macOS
$env:LOG_LEVEL="WARNING"; java -jar target/task-tracker-1.0.jar   # PowerShell
java -Dlog.level=FINE -jar target/task-tracker-1.0.jar   # any shell
docker run -d -p 8080:8080 -e LOG_LEVEL=FINE --name task-tracker task-tracker
```

In Kubernetes, change `LOG_LEVEL` in `deployment.yaml` and `kubectl apply`.
To replace the whole configuration, pass
`-Djava.util.logging.config.file=path/to/other.properties`.

### Generating traffic

With the app running, `scripts/generate-traffic.sh [sessions]` sends
realistic requests (adds, completes, deletes, page loads, plus occasional bad
input and one malformed request) through the HTTP API. The script writes no
log lines itself; every entry comes from the app handling the requests.

```bash
./scripts/generate-traffic.sh 30
BASE_URL=http://localhost:30080 ./scripts/generate-traffic.sh 30   # Kubernetes NodePort
```

### Examining and filtering

```bash
wc -l logs/task-tracker.0.log                       # how many entries
grep -E " (WARNING|SEVERE) " logs/task-tracker.0.log  # only problems
grep -c "Task added" logs/task-tracker.0.log        # count an event type
grep -A 3 "SEVERE" logs/task-tracker.0.log          # errors with stack trace
grep "req-57 " logs/task-tracker.0.log              # follow one request
grep "id=7 " logs/task-tracker.0.log                 # history of one task
# Most common problems, with numbers masked so similar lines group together:
grep -E " (WARNING|SEVERE) " logs/task-tracker.0.log | cut -c25- | sed -E 's/[0-9]+/#/g' | sort | uniq -c | sort -rn
docker logs task-tracker 2>&1 | grep WARNING
kubectl logs -l app=task-tracker --prefix | grep SEVERE
```

Unit tests for logging behaviour: `TaskStoreLoggingTest` (captures the log
records `TaskStore` produces and checks their levels and content) and
`AppLoggingTest` (the `LOG_LEVEL` parsing).


## Systems monitoring

The app runs in Docker and is monitored from two angles:

| View | Tool | What it shows |
|---|---|---|
| Outside (container) | `docker stats`, `docker ps`, `docker top`, Docker Desktop | CPU %, memory used / limit (MiB), PIDs, network I/O, health status |
| Inside (application) | `GET /health` (JSON) | Task counts, requests served, 4xx/5xx counts, average / max request time (ms), JVM heap used / committed / max (MiB), threads, GC count and time |

`AppMetrics.java` builds the `/health` response using `java.lang.management`
(built into the JDK, no new dependencies). `/health` calls are not counted
in the request statistics and are logged at FINE, so polling does not skew
the numbers or flood the INFO log.

The `Dockerfile` has a `HEALTHCHECK` that calls `/health` every 15 s, so
`docker ps` shows the container as `healthy` or `unhealthy`.
`deployment.yaml` uses the same endpoint for Kubernetes readiness and
liveness probes and sets CPU/memory requests and limits.

### Running the monitored container

```bash
mvn clean package
docker build -t task-tracker:monitoring .
docker run -d --name task-tracker -p 8080:8080 --memory 256m --cpus 1 task-tracker:monitoring
docker ps                     # STATUS shows (healthy) after ~15 s
curl http://localhost:8080/health
```

`--memory 256m --cpus 1` give the container fixed limits, so `MEM %` and
`CPU %` in `docker stats` are measured against a known size.

### Collecting measurements

`scripts/monitor.sh <label> [seconds] [interval]` samples `docker stats` and
`/health` together, prints a row per sample, writes
`monitoring-data/<label>.csv` (git-ignored), and prints average/peak values.
`scripts/load-test.sh [workers] [seconds]` runs concurrent simulated users
(page loads, adds, completes) for a fixed time.

```bash
./scripts/monitor.sh baseline 60 5           # idle app
./scripts/monitor.sh workload 75 5           # window 1 ...
./scripts/load-test.sh 8 60                  # ... while this runs in window 2
./scripts/monitor.sh after 60 5              # after the load stops
```

Other useful commands: `docker stats task-tracker` (live view),
`docker top task-tracker` (process inside the container),
`docker inspect --format '{{json .State.Health}}' task-tracker` (health-check history),
`docker logs task-tracker --tail 20`.


## Software profiling

The app is profiled with **VisualVM** (free, from https://visualvm.github.io/),
which attaches to the running JVM and samples what every thread is executing
and what it allocates. No code changes or agents are required.

1. Build and start the app locally (not in Docker, so VisualVM can attach to
   it as a local process):
   ```bash
   mvn clean package
   java -jar target/task-tracker-1.0.jar
   ```
2. Start VisualVM (`bin\visualvm.exe` in the extracted zip). Under
   **Applications → Local**, open the process whose main class is
   `target/task-tracker-1.0.jar`.
3. **Sampler → CPU** (or **Memory**) → start sampling, then run the workload
   from another terminal:
   ```bash
   ./scripts/load-test.sh 8 90
   ```
4. Take a **Snapshot** to keep the results, and use the call tree to drill
   into the hot methods. **Monitor** shows heap and GC activity, **Threads**
   shows thread states.

For a lower-overhead recording, the JDK's built-in Java Flight Recorder can be
used instead; the `.jfr` file opens in VisualVM or JDK Mission Control:

```bash
java -XX:StartFlightRecording:filename=profiling/recording.jfr,settings=profile,dumponexit=true -jar target/task-tracker-1.0.jar
```

`profiling/`, `*.jfr` and `*.nps` (VisualVM snapshots) are git-ignored.


## Infrastructure as Code (Terraform)

`infra/` defines the local runtime environment for the app with
**Terraform** and the `kreuzwerker/docker` provider. Terraform builds the
image and creates, changes and removes everything below; nothing is created
with manual `docker` commands.

| Resource | Purpose |
|---|---|
| `docker_network.app` | Private bridge network `task-tracker-dev-net` |
| `docker_volume.logs[N]` | One log volume per container, mounted at `/app/logs` |
| `docker_image.app` | Image `task-tracker-dev:latest`, built from the `Dockerfile`; rebuilt when the jar changes |
| `docker_container.app[N]` | `replicas` containers on ports `base_port`, `base_port+1`, ...; memory limit, `LOG_LEVEL`, restart policy; Terraform waits for the `/health` HEALTHCHECK |

The desired state lives in `infra/terraform.tfvars` (`replicas`,
`base_port`, `memory_mb`, `log_level`). Inputs are validated (for example
`replicas` 1-5, `log_level` one of the JUL levels).

### Workflow

Requires Terraform 1.5+ and Docker Desktop running.

```bash
mvn clean package            # the image is built from target/task-tracker-1.0.jar
cd infra
terraform init               # downloads the Docker provider
terraform fmt -check
terraform validate
terraform plan -out=dev.tfplan
terraform apply dev.tfplan
terraform output             # app and /health URLs
terraform state list
# change terraform.tfvars, then plan + apply again
terraform destroy
```

On macOS/Linux set `docker_host = "unix:///var/run/docker.sock"` in
`terraform.tfvars`. State (`*.tfstate`) and `.terraform/` are git-ignored;
`.terraform.lock.hcl` is committed. `.dockerignore` keeps the build context
to just the jar.


## Final Project: integrated DevOps workflow

How the pieces from the semester fit together, from a commit to a running,
observable, recoverable deployment:

```
git push / pull request
  -> GitHub Actions CI
       build-and-test     Maven compile + 48 JUnit tests -> jar
       performance-test   start the jar, scripts/load-test.sh (8 workers, 30 s),
                          scripts/perf-gate.sh reads /health: 0 server errors,
                          avg request < 50 ms, else the pipeline fails
       containerize       (main only) docker build with APP_VERSION=<short sha>
                          -> Trivy scan (all findings to Security tab;
                          fixable CRITICAL fails the build) -> push
                          ghcr.io/rthomas134/task-tracker:<sha> and :latest
  -> Kubernetes (Docker Desktop)
       ./scripts/deploy.sh <sha>     rolling update, gated by readiness probes
       ./scripts/watch-rollout.sh    which version/pod answers each request
       kubectl rollout undo          rollback
       kubectl scale                 scaling / load balancing
  -> Operate: logs (kubectl logs, JUL), monitoring (/health, kubectl top,
     docker stats), profiling (VisualVM/JFR), local environment as code
     (infra/, Terraform)
```

### Advanced enhancements

| Enhancement | Where |
|---|---|
| Automated performance testing in CI (performance gate) | `.github/workflows/ci.yml` job `performance-test`, `scripts/perf-gate.sh` |
| Security scanning in the pipeline (Trivy image scan, SARIF to Security tab, CRITICAL gate) | `ci.yml` job `containerize`, `.trivyignore` |
| Container hardening: runs as non-root uid 10001, enforced by `runAsNonRoot` | `Dockerfile`, `deployment.yaml` |
| Rolling deployments with zero downtime (maxUnavailable 0, readiness on /health) | `deployment.yaml`, `scripts/deploy.sh` |
| Rollback procedure | `kubectl rollout undo deployment/task-tracker`, `kubectl rollout history` |
| Kubernetes scaling and load balancing (3 replicas, NodePort Service) | `deployment.yaml`, `service.yaml` |
| Resilience testing via fault injection (`HEALTH_FAIL=true` makes /health return 503) | `TaskTrackerServer.java` |
| Release traceability: commit SHA baked into the image, shown in the footer and `/health` (`version`, `served_by`) | `Dockerfile` (`APP_VERSION`), `AppMetrics.java` |

### Kubernetes walkthrough

Requires Docker Desktop with Kubernetes enabled.

```bash
kubectl apply -f deployment.yaml -f service.yaml
kubectl rollout status deployment/task-tracker
./scripts/watch-rollout.sh 300            # second terminal: http://localhost:30080
./scripts/deploy.sh <short-sha>           # tag from the CI run Summary
kubectl rollout history deployment/task-tracker

# Simulated bad release: new pods never become ready, old pods keep serving
kubectl set env deployment/task-tracker HEALTH_FAIL=true
kubectl get pods -l app=task-tracker      # new pod 0/1 Ready
kubectl rollout undo deployment/task-tracker

kubectl scale deployment/task-tracker --replicas=5
kubectl delete -f deployment.yaml -f service.yaml
```
