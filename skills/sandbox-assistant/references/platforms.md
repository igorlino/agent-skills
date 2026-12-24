# WSL, Windows and macOS

Use this when the machine is not plain Linux, or when a setup that worked on one system is moved to another.
The WSL facts were measured for this skill on WSL2 with kernel 6.18; the macOS facts come from practice there.

## Contents

- [WSL](#wsl)
- [Windows](#windows)
- [macOS](#macos)
- [Moving a setup](#moving-a-setup)

## WSL

A Linux sandbox under WSL has two doors that plain Linux does not have.

- **Windows programs.**
  From an unsandboxed WSL shell, `cmd.exe` starts, and a Windows program is outside every Linux sandbox: it sees the Windows user's files and network.
  Inside bubblewrap, a container, and the own sandboxes of Claude Code, Codex and Antigravity it did not start.
  Check it again in each new setup; the probe does.
- **The Windows drives.**
  `/mnt/c/Users` was readable inside all three agents' own sandboxes.
  Browser profiles, cloud folders and Windows credential files are there.
  A jail that binds only named directories does not show it.
- **Virtualization.**
  A microVM needs `/dev/kvm`, which needs nested virtualization switched on for WSL, and access for the user.
  An access list on the device lasts until WSL restarts, and a new group membership needs a new login.
- Docker Sandboxes 0.57.0 refused a directory under `/mnt/c` when no terminal could confirm it, and warns that file access across that boundary is slow and can fail.
  Keep the work directory in the Linux file system.
- A sandbox tool that is a Windows program, called through WSL, starts Windows processes: a Linux command given to it runs on the Windows side unless the tool is told otherwise.

## Windows

Nothing was run on native Windows for this skill.
The agents that support it use Windows' own containers; read each agent's help for the versions it supports, and probe from inside with a script of your own: the probe here needs bash.

## macOS

- The agents' own sandboxes use Seatbelt there; the table in `references/agent-clis.md` is from Linux and may not hold.
- Paths in a Seatbelt profile must be the resolved ones: `/tmp` is `/private/tmp`.
- bubblewrap does not exist; a container or a virtual machine takes its place for one command.
- Containers run inside a virtual machine of the container product, so a bind mount crosses a file-sharing layer: tools that are built for the host do not run in the container and the other way round, and `node_modules` or build output made on one side breaks on the other.
  Give each side its own.

## Moving a setup

A setup that was proven on one system is unproven on the next.
Run the probe again, and expect differences in three places: what the home directory holds, which sockets exist, and how the network is limited.
