---
description: Analyze a syzkaller crash report and generate a kernel patch using agent teams
argument-hint: <kernel_path> <syzkaller_path> <crash_path>
---

# Syzkaller Crash Fix

The user ran `/syzkaller-crash-fix $ARGUMENTS`.

Parse the arguments — they are 3 positional paths:
1. **kernel_path** — Path to Linux kernel source tree
2. **syzkaller_path** — Path to syzkaller source tree
3. **crash_path** — Path to a syzkaller crash directory containing `description`, `report0`, `log0`, `machineInfo0`

## Procedure

Load the full skill workflow via `Skill("syzkaller-crash-fix")` with the 3 arguments.
