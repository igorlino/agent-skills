#!/usr/bin/env python3
"""Which checks a branch requires, and whether pull requests really report them.

It reads the rules of one branch and the checks that the last pull requests
into it reported, and prints: each required check with how many pull requests
reported it and how it ended, the required checks that no pull request
reported, and the checks that every pull request reports and no rule requires.

A required check that is not reported leaves a pull request waiting for ever.
A required check that ends as "skipped" counts as passed.

It reads with the gh CLI (`gh api`), which must be signed in. It changes
nothing on GitHub and writes no file, unless --save names one.
Rulesets are readable by everyone who can read the repository. The older
branch protection is readable by an administrator only. Without that right
the script asks GitHub, for each pull request, which of its reported checks
are required. A required check that was never reported stays unseen then,
and the script says so.

Usage:
  required-checks.py [--repo OWNER/REPO] [--branch NAME] [--prs 10]
                     [--json] [--save FILE | --from FILE]

  --repo    default: the repository of the current directory
  --branch  default: the default branch of the repository
  --prs     how many pull requests to read, newest change first (1 to 50)
  --json    print the result as JSON
  --save    also write what was read into FILE, to compare later
  --from    read what --save wrote, and do not call gh

Exit codes: 0 printed, 1 nothing to read or gh failed, 2 wrong argument.
"""

import argparse
import json
import subprocess
import sys

NAME = "required-checks"


def gh(path, optional=False):
    """The JSON of one GET. With optional, a refusal gives (None, message)."""
    try:
        done = subprocess.run(
            ["gh", "api", path], capture_output=True, text=True, check=False
        )
    except FileNotFoundError:
        sys.exit(f"{NAME}: gh not found; see https://cli.github.com")
    if done.returncode != 0:
        if optional:
            return None, done.stderr.strip()
        sys.stderr.write(done.stderr)
        sys.exit(1)
    data = json.loads(done.stdout)
    return (data, "") if optional else data


QUERY = """query($owner:String!,$name:String!,$number:Int!){
 repository(owner:$owner,name:$name){pullRequest(number:$number){
  commits(last:1){nodes{commit{statusCheckRollup{contexts(first:100){nodes{
   __typename
   ... on CheckRun{name isRequired(pullRequestNumber:$number)}
   ... on StatusContext{context isRequired(pullRequestNumber:$number)}
  }}}}}}}}}"""


def required_on(repo, number):
    """The names of the reported checks of one pull request that are required."""
    owner, name = repo.split("/", 1)
    done = subprocess.run(
        ["gh", "api", "graphql", "-f", f"query={QUERY}", "-F", f"owner={owner}",
         "-F", f"name={name}", "-F", f"number={number}"],
        capture_output=True, text=True, check=False,
    )
    if done.returncode != 0:
        return []
    try:
        pull = json.loads(done.stdout)["data"]["repository"]["pullRequest"]
        rollup = pull["commits"]["nodes"][0]["commit"]["statusCheckRollup"]
        nodes = rollup["contexts"]["nodes"]
    except (KeyError, IndexError, TypeError):
        return []
    return sorted({
        node.get("name") or node.get("context")
        for node in nodes if node.get("isRequired")
    })


def read(args):
    repo = args.repo
    if not repo:
        try:
            repo = subprocess.run(
                ["gh", "repo", "view", "--json", "nameWithOwner", "--jq", ".nameWithOwner"],
                check=True, capture_output=True, text=True,
            ).stdout.strip()
        except (FileNotFoundError, subprocess.CalledProcessError):
            sys.exit(f"{NAME}: no repository here; pass --repo OWNER/REPO")
    branch = args.branch or gh(f"repos/{repo}").get("default_branch")
    data = {"repo": repo, "branch": branch}
    data["rules"] = gh(f"repos/{repo}/rules/branches/{branch}?per_page=100")
    classic, why = gh(
        f"repos/{repo}/branches/{branch}/protection/required_status_checks",
        optional=True,
    )
    data["classic"] = classic
    # "Branch not protected" is an answer. Any other refusal means that the
    # older protection could not be read, mostly for lack of the admin right.
    data["classic_unread"] = (
        "" if classic is not None or "not protected" in why.lower() else why
    )
    pulls = gh(
        f"repos/{repo}/pulls?state=all&base={branch}&per_page={args.prs}"
        "&sort=updated&direction=desc"
    )
    data["pulls"] = []
    for pull in pulls:
        sha = pull["head"]["sha"]
        runs = []
        page = 1
        while page <= 5:
            got = gh(f"repos/{repo}/commits/{sha}/check-runs?per_page=100&page={page}")
            runs += got.get("check_runs", [])
            if len(runs) >= got.get("total_count", 0) or not got.get("check_runs"):
                break
            page += 1
        status = gh(f"repos/{repo}/commits/{sha}/status?per_page=100")
        data["pulls"].append({
            "number": pull["number"],
            "sha": sha,
            "required_here": (
                required_on(repo, pull["number"]) if data["classic_unread"] else []
            ),
            "checks": [
                {
                    "name": run.get("name"),
                    "result": run.get("conclusion") or run.get("status"),
                    "suite": (run.get("check_suite") or {}).get("id"),
                }
                for run in runs
            ] + [
                {"name": one.get("context"), "result": one.get("state"), "suite": None}
                for one in status.get("statuses", [])
            ],
        })
    return data


def judge(data):
    required = []
    queue = False
    for rule in data.get("rules") or []:
        if rule.get("type") == "merge_queue":
            queue = True
        if rule.get("type") != "required_status_checks":
            continue
        for one in (rule.get("parameters") or {}).get("required_status_checks") or []:
            if one.get("context") not in required:
                required.append(one.get("context"))
    classic = data.get("classic") or {}
    for name in classic.get("contexts") or []:
        if name not in required:
            required.append(name)

    from_rules = len(required)
    for pull in data["pulls"]:
        for name in pull.get("required_here") or []:
            if name not in required:
                required.append(name)

    with_checks = [pull for pull in data["pulls"] if pull["checks"]]
    seen = {}
    for pull in with_checks:
        names = {}
        for check in pull["checks"]:
            names.setdefault(check["name"], []).append(check)
        for name, checks in names.items():
            entry = seen.setdefault(name, {"pulls": 0, "results": {}, "twice": 0})
            entry["pulls"] += 1
            for check in checks:
                result = check["result"]
                entry["results"][result] = entry["results"].get(result, 0) + 1
            # Two suites that report one name for one commit: the workflow ran
            # for two events, and each of the two results can block.
            if len({check["suite"] for check in checks}) > 1:
                entry["twice"] += 1

    total = len(with_checks)
    rows = []
    for name in required:
        entry = seen.get(name, {"pulls": 0, "results": {}, "twice": 0})
        rows.append({
            "name": name,
            "reported": entry["pulls"],
            "results": entry["results"],
            "skipped": entry["results"].get("skipped", 0),
            "twice": entry["twice"],
        })
    return {
        "repo": data["repo"],
        "branch": data["branch"],
        "merge_queue": queue,
        "classic_unread": data.get("classic_unread") or "",
        "required_from_rules": from_rules,
        "pulls_read": len(data["pulls"]),
        "pulls_without_checks": [
            pull["number"] for pull in data["pulls"] if not pull["checks"]
        ],
        "pulls_with_checks": total,
        "required": rows,
        "always_and_not_required": sorted(
            name for name, entry in seen.items()
            if total and entry["pulls"] == total and name not in required
        ),
        "sometimes_and_not_required": sorted(
            name for name, entry in seen.items()
            if entry["pulls"] < total and name not in required
        ),
    }


def report(result):
    total = result["pulls_with_checks"]
    print(f"{result['repo']}, branch {result['branch']}: "
          f"{len(result['required'])} required check(s)")
    if result["classic_unread"]:
        found = len(result["required"]) - result["required_from_rules"]
        print("Note: the older branch protection is readable by an administrator "
              f"only. {result['required_from_rules']} of the checks below come from "
              f"rulesets, {found} from what GitHub marks as required on the pull "
              "requests. A required check that no pull request reported is not "
              "in the list.")
    print(f"Pull requests read: {result['pulls_read']}, {total} with checks")
    if result["pulls_without_checks"]:
        numbers = ", ".join(f"#{n}" for n in result["pulls_without_checks"])
        print(f"No check at all on: {numbers} "
              "(a conflict, a run that waits for approval, or no workflow started)")
    print()
    if not result["required"]:
        if result["classic_unread"]:
            print("No required check was found, and the older branch protection "
                  "could not be read: ask an administrator before you conclude.")
        else:
            print("No check is required: a red pull request can be merged, "
                  "and what blocks a merge is only the habit of the people.")
    else:
        head = ("Required check", "Reported", "Ended")
        rows = [head]
        for row in result["required"]:
            ends = ", ".join(
                f"{count} {name}" for name, count in sorted(
                    row["results"].items(), key=lambda kv: str(kv[0]))
            ) or "-"
            rows.append((row["name"], f"{row['reported']} of {total}", ends))
        widths = [max(len(r[i]) for r in rows) for i in range(3)]
        for r in rows:
            print("  ".join(cell.ljust(widths[i]) for i, cell in enumerate(r)).rstrip())
        print()
        never = [row["name"] for row in result["required"] if total and not row["reported"]]
        some = [row["name"] for row in result["required"]
                if 0 < row["reported"] < total]
        skipped = [row["name"] for row in result["required"] if row["skipped"]]
        twice = [row["name"] for row in result["required"] if row["twice"]]
        if never:
            print("Never reported: " + ", ".join(never))
            print("  A pull request waits for such a check for ever. The job was "
                  "renamed or removed, or the rule names a check that never existed.")
        if some:
            print("Not reported by every pull request: " + ", ".join(some))
            print("  Look for a filter on paths or branches at the level of the "
                  "workflow, or for a job that was added or renamed in between.")
        if skipped:
            print("Ended as skipped: " + ", ".join(skipped))
            print("  A skipped check counts as passed. Make sure the skip is on purpose.")
        if twice:
            print("Reported twice for one commit: " + ", ".join(twice))
            print("  Two workflows have a job of this name, or one workflow ran for "
                  "two events. Check which result the rule takes.")
        if not (never or some or skipped or twice):
            print("Every required check was reported by every pull request that was read.")
    if result["merge_queue"]:
        print()
        print("The branch has a merge queue: each workflow that holds a required "
              "check needs the trigger merge_group. This script does not read the queue.")
    extra = result["always_and_not_required"]
    if extra:
        print()
        print("Reported by every pull request and not required: " + ", ".join(extra))
        print("  Each of them can be red at a merge. Decide which of them block.")
    print()
    print("This is what the last pull requests showed, not a proof: a check that "
          "runs only for some paths may not be among them.")


def main():
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("-h", "--help", action="store_true")
    parser.add_argument("--repo")
    parser.add_argument("--branch")
    parser.add_argument("--prs", type=int, default=10)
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
    if args.source and args.save:
        sys.stderr.write(f"{NAME}: --save and --from do not go together\n")
        return 2
    if not 1 <= args.prs <= 50:
        sys.stderr.write(f"{NAME}: --prs is 1 to 50\n")
        return 2

    if args.source:
        with open(args.source, encoding="utf-8") as f:
            data = json.load(f)
    else:
        data = read(args)
        if args.save:
            with open(args.save, "w", encoding="utf-8") as f:
                json.dump(data, f)
    if not data["pulls"]:
        sys.stderr.write(f"{NAME}: no pull request into {data['branch']}\n")
        return 1
    result = judge(data)
    if args.json:
        json.dump(result, sys.stdout, indent=2)
        print()
    else:
        report(result)
    return 0


if __name__ == "__main__":
    sys.exit(main())
