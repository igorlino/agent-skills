#!/usr/bin/env python3
"""Where the time of a GitHub Actions workflow goes, over several runs.

For the last runs of one workflow it prints, for the whole run and for each
job: how long it waited for a runner, how long it ran (median and range), the
minutes it bills, how often it ended last, and how its runs ended.
One run is a sample: runner hardware differs, so read the range, not one value.

It reads with the gh CLI (`gh api`), which must be signed in. It changes
nothing on GitHub and writes no file, unless --save names a directory.

With --failures or --reruns it prints a history and no times:
what a job has caught, and which jobs went from red to green with no change.

Usage:
  run-times.py --workflow ci.yml [--repo OWNER/REPO] [--branch main]
               [--event push] [--limit 20] [--steps JOB] [--json]
               [--failures JOB | --reruns] [--save DIR | --from DIR]

  --workflow  the file name of the workflow, or its id
  --repo      default: the repository of the current directory
  --branch    only runs of this branch
  --event     only runs of this event (push, pull_request, schedule, ...)
  --limit     how many completed runs to read (default 20, at most 100)
  --steps     also print the steps of this job (its exact name)
  --failures  list each run in which this job failed: the commit, the step
              that failed, and whether a later attempt of the same run passed
  --reruns    list the jobs that failed and then passed in a later attempt of
              the same run, so on the same commit
  --json      print the numbers as JSON
  --save      also write what was read into DIR, to compare later
  --from      read what --save wrote, and do not call gh

Exit codes: 0 printed, 1 nothing to measure or gh failed, 2 wrong argument.
"""

import argparse
import json
import math
import os
import statistics
import subprocess
import sys
from datetime import datetime

# Conclusions that say nothing about the code: their durations are cut short
# or never started, so they are counted and kept out of the medians.
NO_VERDICT = {"cancelled", "skipped", "neutral", "stale", None}


def gh(path):
    try:
        out = subprocess.run(
            ["gh", "api", path], check=True, capture_output=True, text=True
        ).stdout
    except FileNotFoundError:
        sys.exit("run-times: gh not found; see https://cli.github.com")
    except subprocess.CalledProcessError as err:
        sys.stderr.write(err.stderr)
        sys.exit(1)
    return json.loads(out)


def when(text):
    return datetime.fromisoformat(text.replace("Z", "+00:00")) if text else None


def seconds(start, end):
    a, b = when(start), when(end)
    if a is None or b is None:
        return None
    return max(0.0, (b - a).total_seconds())


def clock(value):
    if value is None:
        return "-"
    value = int(round(value))
    return f"{value // 60}m{value % 60:02d}s" if value >= 60 else f"{value}s"


def spread(values):
    """Median, lowest and highest of a list, or None when it is empty."""
    if not values:
        return None
    return {
        "median": statistics.median(values),
        "min": min(values),
        "max": max(values),
        "n": len(values),
    }


def show(stat):
    if stat is None:
        return "-"
    if stat["n"] == 1:
        return f"{clock(stat['median'])} (1 run)"
    return f"{clock(stat['median'])} ({clock(stat['min'])} to {clock(stat['max'])})"


def load(args):
    """The runs, the jobs of the last attempt of each, and for a run that was
    started again the jobs of all its attempts."""
    if args.source:
        with open(os.path.join(args.source, "runs.json"), encoding="utf-8") as f:
            runs = json.load(f)
        jobs = {}
        attempts = {}
        for run in runs:
            name = os.path.join(args.source, f"jobs-{run['id']}.json")
            with open(name, encoding="utf-8") as f:
                jobs[run["id"]] = json.load(f)
            name = os.path.join(args.source, f"attempts-{run['id']}.json")
            if os.path.exists(name):
                with open(name, encoding="utf-8") as f:
                    attempts[run["id"]] = json.load(f)
        return runs, jobs, attempts

    repo = args.repo
    if not repo:
        try:
            repo = subprocess.run(
                ["gh", "repo", "view", "--json", "nameWithOwner", "--jq", ".nameWithOwner"],
                check=True, capture_output=True, text=True,
            ).stdout.strip()
        except (FileNotFoundError, subprocess.CalledProcessError):
            sys.exit("run-times: no repository here; pass --repo OWNER/REPO")
    query = f"per_page={args.limit}&status=completed"
    if args.branch:
        query += f"&branch={args.branch}"
    if args.event:
        query += f"&event={args.event}"
    listing = gh(f"repos/{repo}/actions/workflows/{args.workflow}/runs?{query}")
    runs = listing.get("workflow_runs", [])
    jobs = {}
    attempts = {}
    for run in runs:
        got = gh(f"repos/{repo}/actions/runs/{run['id']}/jobs?per_page=100")
        jobs[run["id"]] = got.get("jobs", [])
        if (run.get("run_attempt") or 1) > 1:
            got = gh(f"repos/{repo}/actions/runs/{run['id']}/jobs"
                     "?per_page=100&filter=all")
            attempts[run["id"]] = got.get("jobs", [])
    if args.save:
        os.makedirs(args.save, exist_ok=True)
        with open(os.path.join(args.save, "runs.json"), "w", encoding="utf-8") as f:
            json.dump(runs, f)
        for run_id, items in jobs.items():
            name = os.path.join(args.save, f"jobs-{run_id}.json")
            with open(name, "w", encoding="utf-8") as f:
                json.dump(items, f)
        for run_id, items in attempts.items():
            name = os.path.join(args.save, f"attempts-{run_id}.json")
            with open(name, "w", encoding="utf-8") as f:
                json.dump(items, f)
    return runs, jobs, attempts


FAILED = {"failure", "timed_out"}


def history(runs, jobs, attempts, only=None):
    """Each failure of a job, and whether a later attempt of the same run,
    so of the same commit, passed."""
    found = []
    unknown = 0
    for run in runs:
        again = (run.get("run_attempt") or 1) > 1
        if again and run["id"] not in attempts:
            # Saved by an older version: the earlier attempts are not there.
            unknown += 1
        items = attempts.get(run["id"]) or jobs.get(run["id"], [])
        by_name = {}
        for job in items:
            by_name.setdefault(job.get("name", "?"), []).append(job)
        for name, tries in by_name.items():
            if only and name != only:
                continue
            tries.sort(key=lambda j: j.get("run_attempt") or 1)
            for job in tries:
                if job.get("conclusion") not in FAILED:
                    continue
                attempt = job.get("run_attempt") or 1
                later = [
                    j.get("run_attempt") or 1 for j in tries
                    if (j.get("run_attempt") or 1) > attempt
                    and j.get("conclusion") == "success"
                ]
                found.append({
                    "job": name,
                    "run": run["id"],
                    "attempt": attempt,
                    "day": (run.get("run_started_at") or run.get("created_at") or "")[:10],
                    "commit": (run.get("head_sha") or "")[:8],
                    "event": run.get("event") or "",
                    "branch": run.get("head_branch") or "",
                    "result": job.get("conclusion"),
                    "steps": [
                        step.get("name", "?") for step in job.get("steps") or []
                        if step.get("conclusion") in FAILED
                    ],
                    "passed_in_attempt": later[0] if later else None,
                    "url": job.get("html_url") or run.get("html_url") or "",
                })
    return {
        "runs_read": len(runs),
        "runs_started_again": sum(1 for r in runs if (r.get("run_attempt") or 1) > 1),
        "attempts_unknown": unknown,
        "failures": found,
    }


def report_failures(result, name):
    found = result["failures"]
    print(f"Runs read: {result['runs_read']}. "
          f"'{name}' failed {len(found)} time(s).")
    if result["attempts_unknown"]:
        print(f"Note: for {result['attempts_unknown']} run(s) that were started "
              "again, only the last attempt is known.")
    for one in found:
        steps = "; ".join(one["steps"]) or "no step marked as failed"
        after = (f", passed in attempt {one['passed_in_attempt']}"
                 if one["passed_in_attempt"] else "")
        print(f"  {one['day']}  {one['commit']}  {one['event']} on {one['branch']}  "
              f"attempt {one['attempt']}{after}")
        print(f"      failed at: {steps}")
        if one["url"]:
            print(f"      {one['url']}")
    if not found:
        print("That is no proof that the job catches nothing: these are the "
              "last runs only, and a fault that a person repaired before the "
              "push never got here.")
        return
    same = sum(1 for one in found if one["passed_in_attempt"])
    print()
    if same:
        print(f"{same} of {len(found)} passed in a later attempt of the same "
              "commit: there the cause was outside the change.")
    print(f"{len(found) - same} did not pass on the same commit: each was a fault "
          "that the job caught, or a cause outside the change that nobody tried "
          "again. Read the step and the log to tell them apart.")
    print("Before a cut of this job, say for each fault that it caught which "
          "other job would have caught it.")


def report_reruns(result):
    flips = [one for one in result["failures"] if one["passed_in_attempt"]]
    print(f"Runs read: {result['runs_read']}, "
          f"{result['runs_started_again']} started again.")
    if result["attempts_unknown"]:
        print(f"Note: for {result['attempts_unknown']} of them only the last "
              "attempt is known.")
    if not flips:
        print("No job failed and then passed in a later attempt of the same run.")
        return
    per_job = {}
    for one in flips:
        per_job.setdefault(one["job"], []).append(one)
    print("Failed, then passed on the same commit:")
    for name, items in sorted(per_job.items(), key=lambda kv: -len(kv[1])):
        print(f"  {name}: {len(items)} time(s)")
        steps = {}
        for one in items:
            for step in one["steps"] or ["no step marked as failed"]:
                steps[step] = steps.get(step, 0) + 1
        for step, count in sorted(steps.items(), key=lambda kv: -kv[1]):
            print(f"      {count} at: {step}")
    print()
    print("The code did not change between the attempts, so each of these has a "
          "cause outside it: a test that depends on timing or order, the runner, "
          "or the network. The step says where to look. A job that does this "
          "often teaches people to start it again without reading it.")


def measure(runs, jobs, steps_of):
    result = {
        "runs_read": len(runs),
        "reruns_left_out": 0,
        "run_conclusions": {},
        "wall": None,
        "jobs": [],
        "steps": None,
    }
    walls = []
    per_job = {}
    order = []
    per_step = {}
    step_order = []

    for run in runs:
        concl = run.get("conclusion")
        result["run_conclusions"][concl] = result["run_conclusions"].get(concl, 0) + 1
        # A second attempt ran only a part of the jobs, on a warm cache: it is
        # no sample of the workflow.
        if (run.get("run_attempt") or 1) > 1:
            result["reruns_left_out"] += 1
            continue
        items = jobs.get(run["id"], [])
        ended = [j for j in items if j.get("completed_at") and j.get("started_at")]
        last = None
        if ended:
            last = max(ended, key=lambda j: when(j["completed_at"]))
            if concl == "success":
                wall = seconds(run.get("run_started_at") or run.get("created_at"),
                               last["completed_at"])
                if wall is not None:
                    walls.append(wall)
        for job in items:
            name = job.get("name", "?")
            if name not in per_job:
                order.append(name)
                per_job[name] = {
                    "wait": [], "run": [], "billed": [], "last": 0,
                    "conclusions": {}, "labels": job.get("labels") or [],
                }
            entry = per_job[name]
            jc = job.get("conclusion")
            entry["conclusions"][jc] = entry["conclusions"].get(jc, 0) + 1
            if last is not None and job is last and concl == "success":
                entry["last"] += 1
            if jc in NO_VERDICT:
                continue
            wait = seconds(job.get("created_at"), job.get("started_at"))
            ran = seconds(job.get("started_at"), job.get("completed_at"))
            if wait is not None:
                entry["wait"].append(wait)
            if ran is not None:
                # GitHub rounds each job up to a whole minute.
                entry["billed"].append(max(1, math.ceil(ran / 60)))
                if jc == "success":
                    entry["run"].append(ran)
            if steps_of and name == steps_of and jc == "success":
                for step in job.get("steps") or []:
                    took = seconds(step.get("started_at"), step.get("completed_at"))
                    if took is None or step.get("conclusion") != "success":
                        continue
                    label = step.get("name", "?")
                    if label not in per_step:
                        step_order.append(label)
                        per_step[label] = []
                    per_step[label].append(took)

    result["wall"] = spread(walls)
    for name in order:
        entry = per_job[name]
        result["jobs"].append({
            "name": name,
            "labels": entry["labels"],
            "wait": spread(entry["wait"]),
            "run": spread(entry["run"]),
            "billed_minutes": spread(entry["billed"]),
            "ended_last": entry["last"],
            "conclusions": entry["conclusions"],
        })
    if steps_of:
        result["steps"] = [
            {"name": label, "run": spread(per_step[label])} for label in step_order
        ]
    return result


def report(result, steps_of):
    measured = result["runs_read"] - result["reruns_left_out"]
    ends = ", ".join(
        f"{count} {name}" for name, count in sorted(
            result["run_conclusions"].items(), key=lambda kv: str(kv[0]))
    )
    print(f"Runs read: {result['runs_read']} ({ends})")
    if result["reruns_left_out"]:
        print(f"Left out: {result['reruns_left_out']} with a second attempt; "
              "a re-run is no sample of the workflow")
    print(f"Whole run, start to the end of the last job, green runs only: "
          f"{show(result['wall'])}")
    if measured < 5:
        print(f"Note: {measured} run(s) measured. Fewer than 5 says little: "
              "the same work can take nearly twice as long on another runner.")
    print()
    head = ("Job", "Wait for a runner", "Run time, green runs", "Billed min",
            "Ended last", "Not green")
    rows = [head]
    for job in result["jobs"]:
        other = ", ".join(
            f"{count} {name}" for name, count in sorted(
                job["conclusions"].items(), key=lambda kv: str(kv[0]))
            if name != "success"
        ) or "-"
        billed = job["billed_minutes"]
        rows.append((
            job["name"],
            show(job["wait"]),
            show(job["run"]),
            "-" if billed is None else f"{billed['median']:g}",
            str(job["ended_last"]) if job["ended_last"] else "-",
            other,
        ))
    widths = [max(len(row[i]) for row in rows) for i in range(len(head))]
    for row in rows:
        print("  ".join(cell.ljust(widths[i]) for i, cell in enumerate(row)).rstrip())
    print()
    print("Billed min is the median of one run of the job, rounded up as GitHub "
          "rounds it. Whether a minute costs money depends on the runner and the "
          "repository: read the pricing page.")
    print("The job that ends last sets the wait. A saving in another job cuts "
          "minutes, not the wait.")
    if steps_of:
        print()
        if not result["steps"]:
            print(f"No green run has a job named '{steps_of}'.")
            return
        print(f"Steps of '{steps_of}', green runs only:")
        width = max(len(step["name"]) for step in result["steps"])
        for step in result["steps"]:
            print(f"  {step['name'].ljust(width)}  {show(step['run'])}")
        print("A step holds many commands: for the time inside it, read the "
              "timestamps of the log, or make the script print its own.")


def main():
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("-h", "--help", action="store_true")
    parser.add_argument("--workflow")
    parser.add_argument("--repo")
    parser.add_argument("--branch")
    parser.add_argument("--event")
    parser.add_argument("--limit", type=int, default=20)
    parser.add_argument("--steps")
    parser.add_argument("--failures")
    parser.add_argument("--reruns", action="store_true")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--save")
    parser.add_argument("--from", dest="source")
    try:
        args = parser.parse_args()
    except SystemExit:
        sys.exit(2)
    if args.help:
        print(__doc__.strip())
        return 0
    if not args.source and not args.workflow:
        sys.stderr.write("run-times: --workflow is needed (or --from DIR)\n")
        return 2
    if args.source and args.save:
        sys.stderr.write("run-times: --save and --from do not go together\n")
        return 2
    if args.failures and args.reruns:
        sys.stderr.write("run-times: --failures and --reruns do not go together\n")
        return 2
    if not 1 <= args.limit <= 100:
        sys.stderr.write("run-times: --limit is 1 to 100\n")
        return 2

    runs, jobs, attempts = load(args)
    if not runs:
        sys.stderr.write("run-times: no completed run matches\n")
        return 1
    if args.failures or args.reruns:
        result = history(runs, jobs, attempts, args.failures)
        if args.json:
            json.dump(result, sys.stdout, indent=2)
            print()
        elif args.failures:
            report_failures(result, args.failures)
        else:
            report_reruns(result)
        return 0
    result = measure(runs, jobs, args.steps)
    if args.json:
        json.dump(result, sys.stdout, indent=2)
        print()
    else:
        report(result, args.steps)
    return 0


if __name__ == "__main__":
    sys.exit(main())
