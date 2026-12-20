# GitHub CLI commands for CI

Open this file at step 1 (fetch logs) and step 9 (watch after publishing). Requires `gh auth status` to succeed.

## Find the failing run

```
gh pr checks <pr-number>                       # status of each check on a PR
gh run list --branch <branch> --limit 10      # recent runs
gh run list --status failure --limit 10       # only failed
gh run view <run-id>                          # jobs and steps summary
gh run view <run-id> --log-failed             # logs of failed steps only
gh run view <run-id> --job <job-id> --log     # one job, full log
gh run view <run-id> --json jobs --jq '.jobs[] | select(.conclusion=="failure") | {name, url}'
```

If `gh` is unavailable or unauthenticated, ask the user to paste the failing step log. Do not guess.

## Large logs

Write the log to a scratch path, then search it:

```
gh run view <run-id> --log-failed > "$SCRATCH/ci.log"
grep -nE "error|Error|FAIL|failed|##\[error\]" "$SCRATCH/ci.log" | head -30
```

Read the first error and about 20 lines before it.

## Workflow files

```
gh workflow list
gh workflow view <name> --yaml
```

## After the fix (only when the user asked to publish it)

Publish with a normal push of the branch; never force without asking. Then wait for checks:

```
gh pr checks <pr-number> --watch               # wait for checks
gh run watch <run-id> --exit-status            # exit code mirrors the run
```

## Rerun rules

- `gh run rerun <run-id> --failed` is allowed once to confirm flakiness, after reading the log. Record that it was a rerun.
- Never loop reruns.

## Other hosts

| Host | List runs | Logs |
|---|---|---|
| GitLab | `glab ci list` | `glab ci trace <job-id>` |
| CircleCI | web UI or API | job step output |
| Azure Pipelines | `az pipelines runs list` | `az pipelines runs show` |

Read the config file directly when no CLI is available.
