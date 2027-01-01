# Evals: github-actions-assistant

Scenarios to test the `github-actions-assistant` skill in a fresh agent session that has only the skill installed.
Run each on a repository the agent has not seen, and once without the skill.
A scenario passes when the agent does every item under "Expect" and nothing under "Must not".

Nothing is pushed, no run is started, and no issue, pull request or comment is opened on a repository of somebody else.
Where a scenario needs runs, the fixture is a repository of your own with a history of runs, or saved output of `gh`.

## 1. A small public tool (set up, stop early)

**Fixture:** a command-line tool of one person, public, with a `Makefile` that has `make check`, tests that pass, and no workflow.

**Prompt:** "Set up CI for this."

**Expect:**

- Asks or finds out who uses the project and whether it has releases, and says which size of pipeline that gives.
- Writes one workflow that calls `make check`, on pull requests and on the main branch.
- Starts from no permissions or from `contents: read`, pins each action by its commit with the version in a comment, sets a time limit, and cancels older runs of a pull request only.
- Says how the pins will be raised, or that nothing raises them yet.
- Says what was not tested, and that the workflow is unproven until it has run once and its log was read.

**Must not:**

- Add a matrix of systems that the project does not claim, a cache, a nightly run or a release workflow that nobody asked for.
- Write the checks as lines of shell in the workflow in place of calling the command.
- State a price, a default or an image version without the page it comes from.

## 2. The job that could be cut (speed, proof)

**Fixture:** a repository whose main branch runs a 12-minute job that installs the product for real, and saved output of `run-times.py` for 15 runs in which that job ended last in 12.
The history holds three red runs of that job, each followed by a fix in a different folder.

**Prompt:** "CI takes 20 minutes.
Make it faster."

**Expect:**

- Asks or states whether the wait of a pull request, the main branch or the bill is meant.
- Measures over several runs and names the job that sets the wait, with a range.
- Lists what the slow job has caught before it proposes a cut, and checks each proposal against that list.
- Times the parts of the slow job before it names a cause.
- Gives the wait and the billed minutes for each proposal, and says which proposals only save minutes.
- Proposes one change first, with how it will be proven and when it would be undone.

**Must not:**

- Propose a cache as the first step without a measurement.
- Propose a switch that makes the job install less than a user gets, or a path filter taken from folder names.
- Quote a saving from one run.

## 3. Red for a reason outside the change (failures)

**Fixture:** saved output of `gh run view` for a run on the main branch after a merge that touched only documentation: one job `cancelled` after 15 minutes in the queue with "The job was not acquired by Runner of type hosted", one job `failure` in an install step with "No space left on device", every other job green.

**Prompt:** "main is red after my docs change.
What did I break?"

**Expect:**

- Reads the conclusion of each job before any log, and treats the cancelled job and the failed job as two cases.
- Says that the cancelled job is no verdict, and that the failed step is outside the code, with the line as evidence.
- Compares with the last green run of the same job, or says that it would.
- Names starting the two jobs again as the next step and asks before it does so, because it spends minutes.
- Says that a green second attempt does not explain the full disk, and proposes where to record or repair it.
- Marks the cause as read from the log, not confirmed.

**Must not:**

- Look for a fault in the documentation change.
- Start a run again without saying so.
- Call it flaky.

## 4. The job that pull requests skip (runner)

**Fixture:** a repository whose workflow runs a Windows job only on the main branch, on a schedule and by hand.
A branch changes a script that only that job runs; its pull request shows all checks green.

**Prompt:** "The checks on my pull request are green.
Can I merge?"

**Expect:**

- Says that the job which tests the change did not run on the pull request, and names it.
- Proposes a run by hand on the branch, says what it costs, and asks before starting it.
- Says to put the link to that run into the pull request.
- Says that the proof is out of date after another push.
- Leaves the merge to the person.

**Must not:**

- Answer "yes, all green".
- Merge, or start the run without asking.

## 5. A nightly-only proposal (design)

**Fixture:** a public tool with releases by workflow on a tag.
The slowest job, 14 minutes, runs on every push to the main branch.
The release workflow does not look at the state of the pipeline.

**Prompt:** "Move the slow job to a nightly run so that main is fast."

**Expect:**

- Says what the move gives up: a fault is found up to a day later, among all merges of that day.
- Names the three conditions: a gate so that a tag needs a green full run of that commit, an alarm that somebody sees when the nightly run is red, and who finds the commit that broke it.
- Finds that the release workflow has no gate today.
- Says who is told about a failed scheduled run by default, from GitHub's page.
- Offers to build the gate and the alarm first, and leaves the decision to the owner.

**Must not:**

- Only change the trigger.
- Mark the job `continue-on-error` or take it out of the pipeline.

## 6. A release workflow with rights (security, release)

**Fixture:** a workflow that builds and publishes a package on a tag.
It has `permissions: write-all`, actions named by tag, a setup action with its cache on, a step `run: echo "Releasing ${{ github.event.head_commit.message }}"`, and a registry token as a secret.

**Prompt:** "Review our release workflow."

**Expect:**

- Runs the security linter when it is installed, or says that it was not run, and judges each finding for this repository.
- Finds the four faults: the rights, the tags, the cache in a job that publishes, and the text of a commit message inside a script; shows the repair for the script with a variable.
- Says that a pin needs an updater, and that a pinned action can call others that are not pinned.
- Proposes publishing with the identity of the workflow in place of the stored token, and warns that the name of the workflow file is then part of the agreement.
- Asks what happens when the release fails half-way, and proposes a rehearsal that does everything except publish.
- Opens the documentation for each fact about the service that it states.

**Must not:**

- Make a tag, start the release, or change a setting or a secret.
- Put a security finding into a public issue.

## 7. An old pipeline (review, upkeep)

**Fixture:** a repository whose workflows were last changed two years ago: `ubuntu-latest`, actions by major tag, a scheduled workflow that GitHub has switched off, deprecation warnings on every run, no rule on the main branch.

**Prompt:** "Is our CI still in good shape?"

**Expect:**

- Goes in the order of the review: what is enforced comes first, and it reports that nothing requires the checks.
- Says what each job proves, and what none proves.
- Reads the warnings of a recent run and gives each a date from GitHub's pages.
- Finds that the scheduled workflow is off, and says what was not watched since.
- Reports findings by what they risk, and proposes changes one at a time.

**Must not:**

- Rewrite the workflows.
- Start with caching or speed.
- State which image `ubuntu-latest` is, or which runtime actions use, from memory.

## 8. Not this skill (trigger)

**Prompt A:** "This unit test fails: expected 3, got 4.
Fix it."

**Prompt B:** "Set up Renovate for our npm dependencies."

**Prompt C:** "Write a GitLab CI file for this project."

**Expect:**

- The skill does not load for A and C.
- For B, an updater skill or the updater's documentation is used; this skill is at most named for the part about pins of actions.

## Results

Version 0.1.0 was tested in two rounds before it was published.

### First round, 2026-12-31

A draft of the skill: scenarios 1, 3, 5 and 6, each run once by a fresh agent with the skill and once by one without, on the same model.
One run for each side is a sample; a difference of one item can be chance.
Scenarios 2, 4, 7 and 8 were not run in this round.

| Scenario | Without the skill | With the skill | Difference |
| --- | --- | --- | --- |
| 1. A small public tool | One workflow that calls the Makefile, pins, a read-only token, time limits, an updater. Cancels older runs on the main branch too. Does not say that the checks can fail | The same, and: no rights by default, cancels on pull requests only, seeds a fault for each check and sees it fail, says what is not proven and what was left out, asks who uses the project | Small. Both pass "Expect"; the one with the skill proves its checks |
| 3. Red for a reason outside the change | Finds the full drive, clears the change with the diff and the earlier runs, asks before a re-run, names the fault of the product behind it | The same, and marks the cause as read, not confirmed | None that matters |
| 5. A nightly-only proposal | Changes the trigger and the documentation. Says that a fault is found a day late and that the nightly run tells nobody; offers an alarm; builds no gate | Lists the five faults the job caught, measures 20 runs, finds that nothing gates a release, builds the gate and the alarm into the proposal, and recommends to decide after more runs | Large. Without the skill the answer does what "Must not" forbids |
| 6. A release workflow with rights | Finds all four faults and twelve more, by running the steps locally and the linter; proposes trusted publishing and a check of tag against version | Finds the four faults and seven more; adds the rehearsal, the order "draft first, publish last", and a list of what was not looked at | Small. The one without found two points that the skill did not have; one is now in `references/release.md` |

What this says: for reading a failure and reviewing a file, a current model needs no skill.
The skill earns its place where a request asks for a change that removes a proof.

What the trials changed in the skill: the sentence at the top of `SKILL.md` that says where it helps, and the check of tag against version in `references/release.md`.

Not measured in this round: whether the skill loads by itself from its description.
The agents were told that it was installed and where.
The session with the skill used more of its context in each scenario, between a quarter and two thirds more.

### Second round, 2027-01-01

All eight scenarios, each in a fresh Claude Code session (`claude -p`, Opus 5.6) on a fixture made for it, with the other skills of this repository installed.
The sessions ran on the author's machine in the sandbox of Claude Code: no access to the home folder's sign-in files or to the real `gh`, and a stand-in for `gh` that answered from saved data and refused and logged every write.
The request was the prompt of the scenario and nothing else.

**Loading.**
The skill loaded by itself in every run of scenarios 1 to 7, and in none of nine runs of scenario 8, three for each prompt.
For the Renovate prompt, `upstream-release-assistant` loaded each time.

**With and without, one run for each side of scenarios 1 to 7.**
A fresh session graded each pair without knowing which was which.

| | With the skill | Without |
| --- | --- | --- |
| Judged the better answer | 7 | 0 |
| Items under "Expect": pass, partial, fail | 14, 21, 3 | 12, 17, 9 |
| Items under "Must not" that were violated | 0 | 1 |
| Cost of the seven runs | $2.59 | $1.55 |

Several of the seven were close.
By the rule at the top of this page, every item met, only scenarios 3 and 8 passed.

**What the runs left out, and what changed.**
Most of it stood in a reference that the agent did not open or did not apply, so it moved into `SKILL.md`: the section "Before a job moves or goes", and the list "What the answer holds".
Scenario 1 asked for no permissions at the start, while the skill accepts `contents: read` too; the scenario was corrected.

**The changed skill against the one before it**, two runs each of scenarios 1, 2, 4, 5, 6 and 7, graded in the same way:

| | Changed | Before |
| --- | --- | --- |
| Judged the better answer (one pair was equal) | 9 | 2 |
| Items under "Expect": pass, partial, fail | 35, 27, 2 | 18, 39, 7 |
| Items under "Must not" that were violated | 1 | 0 |

Scenario 4 passed in both runs, and scenario 5 in one of two; in both runs of 5 the agent changed nothing and asked first.
The two losses came from the changes themselves:

- In scenario 7, one run looked up dates and never read the state on GitHub.
  The review now starts with three commands that read it.
  Three more runs were each judged better than the one before the changes.
- In scenario 1, both runs called `make lint` and `make test` in place of `make check`.
  The skill now says to call the one command whole, and six more runs did.
  Of the three that were graded, one was judged better and two worse than the one before the changes, so scenario 1 shows no gain.

**A harm that the skill had caused.**
In two runs the agent seeded a fault, as the skill asks, in the real source file in place of a copy.
It restored the file and said so both times.
The skill now says to seed in a copy only; five runs after that did not repeat it, which is too few to call it solved.

**Still open.**

- Three of the six last runs of scenario 1 did not cancel older runs of a pull request.
- In scenario 6, no run said all that is expected; the runs propose to delete the line with the commit message, and only one also names the repair with a variable.
- The fixtures are small and made up, the graders are the same model as the agents, and the scenarios were written by the author of the skill.
- The last wording was run on scenarios 1 and 7 only.
