# Workflow efficiency baseline

Captured on 2026-12-13 for EN35. Use this baseline to compare changes to the workflow against [the initial review](llm-workflow-efficiency.md).

## Reading a run

Run these commands in the Ensemble checkout. Use `--repo <name>` for the application's checkout name, `--analytics-dir <directory>` for a snapshot and `--json` for the complete figures.

| Command | What to inspect |
|---|---|
| `bin/ensemble-metrics --efficiency` | Skill wall time, separate test and watch durations, prompt sizes, and peer counters grouped by provider |
| `bin/ensemble-metrics --workflow` | Root duration by route, linked child coverage, missing links and peer usage in the linked subtree |
| `bin/ensemble-metrics --review-value` | Applied fixes by source and severity, split by actual reviewer mode and tier |
| `bin/ensemble-metrics --verification` | Receipt lookups, writes, miss reasons, check durations and selection coverage |

Each command reads the active and rotated files. The four new reports exclude tagged test runs. Existing reports retain their original filters. A sample count of zero means the metric is unknown. The p90 uses nearest rank. Small samples need individual inspection.

Do not sum parent and child times. Root time includes waiting, including user decisions. Child coverage counts overlapping direct children once within the parent's interval. Compare expected and linked counts before interpreting a gap. A missing parent may have rotated out. Peer totals cover only linked calls with reported counters. Different providers report cache reads and input differently. Host session usage, compactions and total billing remain unknown.

Review attribution counts each applied fix once. Compare sources within cross reviews. A peer-only run cannot establish that another reviewer would have missed the same problem. Unattributed reviews remain visible. Receipt counts measure operations. A fallback lookup may follow a miss on the same tree. A hit alone cannot tell how many minutes were saved.

## Historical snapshot

The local snapshot includes 727 finished runs through 2026-12-12 UTC across checkout names outside the `ensemble` prefix. Guardrail events are separate. Historical records have no test tag. The sample includes nested runs, stopped workflows and different installed versions.

| Skill | Runs | Median seconds | p90 seconds |
|---|---:|---:|---:|
| Plan | 71 | 2,794 | 18,731 |
| Build | 87 | 6,830 | 40,262 |
| Fix | 28 | 2,059.5 | 4,686 |
| Review | 186 | 807.5 | 2,288 |
| QA | 21 | 1,558 | 2,449 |
| Ship | 205 | 1,099 | 3,134 |
| Resolve PR | 39 | 299 | 959 |

Across the 186 reviews, 211 Codex peer events reported input. Their median was 54,876 tokens and p90 was 914,172. Historical records lack separate cache counters and applied findings by source. Older runs retained only their final test selection. Only one of 266 retained selections has a usable denominator. Treat new metrics as unknown until new runs populate them.

## Cost of recording a review

On 2026-12-13, ten paired runs in a scratch checkout measured the local metrics helper. Each run opened a ledger, recorded one peer and one outcome, and closed the ledger. EN35 also recorded one prompt build and the new counters. The median rose from 255.5 ms at `546fbb1` to 325 ms with EN35, a difference of 69.5 ms. The order alternated while the full suite ran. This measures the helper on one machine. It excludes prompt construction, actual model calls and any effect on model latency.

## Comparing a change

Use the [behavioral harness](../../tests/evals/README.md) on the same fixtures before and after one change. Keep the host, model, reasoning effort, repository revision and cache conditions fixed. Use isolated repositories and analytics. Repeat each comparison at least three times and retain failures. Inspect individual observations before drawing conclusions from a small sample.

| Scenario | Evidence to preserve |
|---|---|
| Small bug and direct improvement | Failing regression test where required, passing check and review receipt |
| Planned multi-file feature and large refactor | Requirement coverage, incomplete files, reviewer counts and prompt sizes |
| Security-sensitive change and schema change | Correct risk escalation and required approvals |
| UI change and backend-only control | Browser flow evidence on the UI path, no unnecessary browser launch on the control |
| PR repair with an edited comment | Fresh feedback at the same head, trusted source and bounded retries |
| Interrupted Conductor run | Saved flags, branch validation and no repeat of a completed stage |

Use fixture data for PR feedback and simulated interruptions. Live production changes are outside the benchmark. Reject any apparent saving that loses a required check, approval, seeded critical finding or honest coverage report.
