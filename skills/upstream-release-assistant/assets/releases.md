# TOOL releases and this project

What each release of [TOOL](https://github.com/OWNER/TOOL) was checked for, what it changed here, and what we did about it.
Read it before you raise the pinned version, and add an entry when you do.

## How to check a release

1. **Read the release notes** of every version between the pinned one and the new one.
2. **Run the comparison:** `bash scripts/TOOL-compare.sh <old> <new>`.
   `DIFF` marks a case where the two versions differ; `BROKEN` marks a claim of this project that the new version no longer supports.
3. **Read every `DIFF` and every `BROKEN` line**, and decide for each whether it reaches this project.
4. **Update** the code, the documents and the pins, and add a case to the script for each new claim.
5. **Add an entry below.**

## NEW, from OLD

Checked on YYYY-MM-DD, on SYSTEM.

`bash scripts/TOOL-compare.sh OLD NEW`: N cases, N differ, N claims broken.

| Change | Since | Reaches | What we did |
| --- | --- | --- | --- |
| One change of the release notes | Version | The file and line here, our users, or nothing | The commit, or nothing and why |

**Considered, not applied:** a new option or a cleanup we looked at, and the reason to leave it.

**Not checked:** systems, features and cases nobody ran.
