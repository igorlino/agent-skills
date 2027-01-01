# Windows, WSL2 and macOS runners

Read this when a job runs on a hosted Windows or macOS runner, or inside WSL2 on a Windows runner.
The notes on Windows and WSL come from real runs in late 2026 and from the workflow files of the projects that run WSL; each says how to check it on yours.
What a runner has today is on GitHub's page on [hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners).

## Contents

- [Before you add another system](#before-you-add-another-system)
- [macOS](#macos)
- [Windows](#windows)
- [WSL2 on a Windows runner](#wsl2-on-a-windows-runner)
- [Linux runners are not a user's Linux](#linux-runners-are-not-a-users-linux)

## Before you add another system

A job on a second system proves what differs there, and costs more for each minute and each repair.

- Say what differs: the shell, the paths, the package manager, the file system, a part of the product that exists only there.
  "To be safe" is not a difference.
- Run on it what can differ, and the rest once, on Linux ([speed.md](speed.md#the-levers-cheapest-first)).
- When the expensive system catches a fault, ask whether that system was the reason ([proof.md](proof.md#before-a-cut-the-list-of-faults)).
- Lint on the other system too, when the code has parts that only compile there: a linter on Linux never sees them.
- Ways that projects keep these jobs small: one version of the toolchain there and all versions on Linux; tests there, and coverage and race checks on Linux; only on the main branch, or on a pull request with a label; not in the merge queue.
- Simulating the system with a variable tests the branches of your code, and nothing of the system ([runner.md](runner.md#before-the-first-push-what-a-local-run-shows)).

## macOS

- **Runners are scarce.**
  A job can wait 10 to 15 minutes for one, and after a longer wait GitHub cancels it with "The job was not acquired by Runner of type hosted even after multiple attempts".
  That is a cancel, not a failure: start the job again, and do not look for a fault.
- **Few jobs at a time.**
  The number of macOS jobs that run at once is small and counted for the whole account, so a wide matrix there waits in a line.
- **The dearest minute**, by a large factor ([cost.md](cost.md#how-minutes-are-counted)).
- So keep the macOS job small: what must run there, with the setup cut down, and never a check that Linux gives as well.
- When macOS sets the wait of a pull request by waiting for a runner, no change to the job helps.
  The lever is the tier: run it on the main branch, with [the three conditions](design.md#tiers).
- The image behind `macos-latest` moves to a new system and a new processor type on GitHub's schedule; a job that builds for a certain one names it.
- There are no containers on the hosted macOS runners with Apple processors, so a job that needs Docker does not run there.

## Windows

- **PowerShell 5.1 and a newer PowerShell are both there, and behave differently.**
  With `$ErrorActionPreference = 'Stop'`, 5.1 turns text that a native program writes to its error stream into an error when you redirect that stream.
  Assert the state that results, not captured output: the file exists, the service is registered.
- **An installer changes `PATH` for new processes only.**
  The step that installed a program does not find it; the next step may, depending on how it was installed.
  Check with the full path, or start a new shell.
- **A program installed for one user is in another place** than one installed for all users.
  A check that looks in one place reports "missing" for a program that runs.
- **File operations are slower** than on Linux; a job with many small files shows it most.
- **Line endings and paths**: a checkout can change line endings, and a path can be too long.
  Both show as failures of tools that worked on Linux.

## WSL2 on a Windows runner

A Windows runner can run a Linux distribution in WSL, which makes it the test machine for a product that supports WSL, and for a test that needs Windows and Linux to talk to each other.
Few projects do this: of 40 well-known pipelines none had such a job, and a search of public workflows found about two dozen that run steps inside WSL.
What follows is what they and the cases of this skill ran into.

Say first why the job is in WSL and not on a Linux runner: the product is used there, it translates paths, it calls Windows programs, or it needs a real Linux beside Windows.
A job that only needs Linux belongs on a Linux runner.

### Getting a distribution

Three ways are in use: a setup action for WSL, `wsl --install` or `wsl --import` of a root file system, and the `wsl.exe` that the image already has.

- **Name the version, 1 or 2, and check it.**
  Print `wsl.exe -l -v` into the log after the setup.
  Two projects found a WSL 1 distribution after a setup that they took for WSL 2, and the comments of three projects disagree on what the setup action does by default.
- **WSL 2 needs virtualisation.**
  It runs on the hosted x64 Windows images; on the hosted Windows runner with an ARM processor only WSL 1 works.
  WSL 1 has no real kernel: no network devices of its own, and newer programs may not start.
- **The start of WSL 2 can freeze the whole runner.**
  Then no limit of a step fires, because the runner itself is gone, and GitHub gives up much later.
  Three projects cite the same issue of the runner images for this; one chose WSL 1 because of it.
  Give the **job** a time limit of 10 to 15 minutes above its usual time, and the step that installs a shorter one.
  In the cases of this skill the install hung about once in ten runs.
- **Updating WSL and fetching a distribution fail now and then.**
  Give them a few tries, and cache the distribution or its root file system.
- **A new distribution is a new system.**
  It has the certificates, the packages and the defaults of its image, a first-start command that may wait for a person, and none of what an earlier step did elsewhere.
  That makes it a good "first run" proof, as long as no earlier step of the job has touched it ([proof.md](proof.md#shared-state-hides-faults)).

### Running commands inside

- **The default user is root.**
  A product that refuses root, or that asks for a password, needs a user that the job creates.
- **There is no terminal.**
  Set the package manager to ask nothing, and give a command that might read from the terminal an empty input.
  A guard of the product that wants a person at a terminal refuses there; decide on purpose what it does on a runner ([proof.md](proof.md#a-switch-that-only-the-pipeline-sets)).
- **Variables do not cross by themselves.**
  Only those named in `WSLENV` reach the distribution, and a flag on the name says that the value is a path to translate.
  The files that the runner gives a step, for outputs and for the summary, are paths of Windows.
- **Scripts arrive with Windows line ends.**
  The runner writes the script of a step that way, and a checkout on Windows may convert the files; bash then reads `pipefail` with a carriage return as an unknown option.
  Turn the conversion off before the checkout, and strip the carriage returns in a wrapper that you write yourself.
- **Git Bash rewrites arguments that look like paths.**
  `/mnt/d/x` passed to `wsl.exe` from Git Bash arrives as a path below the Git folder.
  Git for Windows has variables that turn the rewriting off.
- **`wsl.exe` prints UTF-16.**
  Read from PowerShell or a pipe, its output holds NUL bytes between the letters, so a search for a name finds nothing.
  The variable `WSL_UTF8=1` makes it print UTF-8; carriage returns stay, and are removed apart.
- **WSL stops when nothing runs in it.**
  Between two steps the distribution can shut down, and with it a service that a step started.
  Projects keep one process alive in it for the length of the job.
- **Install packages yourself**, with retries and a time limit, when the setup action's own install has neither.

### Files and programs of Windows

- **The Windows drive under `/mnt/c` is not a Linux file system.**
  Changing the times or the mode of a file there can be refused, so a copy that keeps them fails (`cp -p`, Python's `shutil.copy2`).
  Work in the file system of the distribution: check the code out there, or copy it in.
  A mount option for the drive stores Linux permissions; it changes what a user of the product has, so use it for the build and not for the proof.
- **Every file that crosses the border is slow.**
  Unpacking an archive or running a test suite on `/mnt/c` takes several times as long as inside the distribution.
  A check that calls Windows programs took 35 seconds where the same check on Linux took 7.
  Plain Linux work inside the distribution is about as fast as on a Linux runner.
- **The programs of Windows are on the `PATH` of Linux.**
  In one run the `PATH` inside the distribution had 84 folders, 75 of them on the Windows drive.
  `command -v npx` found the Node of Windows, which then wrote into the Windows home folder.
  A script that finds a program must check that it belongs to this system: its path does not start with `/mnt/`.
  A setting of the distribution keeps the Windows folders off `PATH`.
  A product that supports WSL is tested with the default, because that is what its users have.
- **The Windows drive fills up.**
  After the installs of one job it was 95 % full, and a product that checks free space sees that.
- **The network between the two sides is its own subject**: forwarding of localhost, the firewall profile of the WSL adapter, the name server of the distribution.
  A job that connects the two sides prints the addresses it uses.

### Where such a job runs

It is slow to start and fails for reasons of its own, so projects put it on the main branch, on a pull request with a label, or on a schedule, and some mark it as allowed to fail.
Each of those needs what [design.md](design.md#tiers) asks for a later tier.

Start with one line in the log of the job: the version of WSL and of the distribution, the number of processors, the free space on `/` and `/mnt/c`, and the number of `PATH` folders on each side.

## Linux runners are not a user's Linux

- The user may run any command as root without a password.
  A product that asks for a password, or refuses to run as root, behaves differently there and in a container that runs as root.
- There is no terminal, no desktop and no session of a user.
  A virtual display gives programs a `DISPLAY`; it does not give them a person, a login session or a keyring.
- The image holds hundreds of tools.
  A script that happens to need one of them passes there and fails on a new machine of a user.
  For a proof "from nothing", use a container of the bare system inside the job.
- A container that you run locally to stand in for the runner has other tools, another user and another architecture, unless you made them the same.
