# syzkaller-crash-fix

**Automated Linux kernel patch generation from syzkaller crash reports, powered by Claude Code agent teams.**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Claude Code](https://img.shields.io/badge/Claude%20Code-Skill-purple)](https://claude.ai/claude-code)

---

## Overview

`syzkaller-crash-fix` is a [Claude Code](https://claude.ai/claude-code) skill that
automates the complete workflow of analyzing a syzkaller kernel crash report and
generating a Linux kernel patch to fix it.

It uses **three parallel AI agents** to simultaneously analyze:
1. The crashing function's source code
2. The broader subsystem context and callers
3. The syzkaller syscall descriptions that triggered the crash

Then it synthesizes findings, applies a minimal fix to the kernel source, and
outputs a ready-to-submit `.patch` file.

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                   Claude Code (CLI)                         │
│                                                             │
│  /syzkaller-crash-fix <kernel> <syzkaller> <crash>          │
│       │                                                     │
│       ▼                                                     │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐               │
│  │ Agent 1  │   │ Agent 2  │   │ Agent 3  │  ← Parallel   │
│  │ Code     │   │ Context  │   │ Syzkaller│               │
│  │ Analysis │   │ Analysis │   │ Analysis │               │
│  └──────────┘   └──────────┘   └──────────┘               │
│       │              │              │                       │
│       └──────────────┴──────────────┘                       │
│                      │                                      │
│                      ▼                                      │
│  ┌──────────────────────────┐                              │
│  │ Root Cause Analysis &    │                              │
│  │ Fix Design (Sequential   │                              │
│  │ Thinking)                │                              │
│  └──────────────────────────┘                              │
│                      │                                      │
│                      ▼                                      │
│  ┌──────────────────────────┐                              │
│  │ Apply Fix & Generate     │                              │
│  │ Patch (git format-patch) │                              │
│  └──────────────────────────┘                              │
└─────────────────────────────────────────────────────────────┘
```

---

## Prerequisites

- **Claude Code** installed and authenticated
- A **Linux kernel source tree** (git repository)
- A **syzkaller source tree** (for syscall description lookup)
- A **syzkaller crash directory** containing `description`, `report0`, `log0`, `machineInfo0`

---

## Quick Start

```bash
# 1. Clone the project
git clone https://github.com/jiakai-linux/syzkaller-crash-fix.git
cd syzkaller-crash-fix

# 2. Install the skill
./install.sh

# 3. Use it in Claude Code
# In a Claude Code session, run:
#   /syzkaller-crash-fix /path/to/linux /path/to/syzkaller /path/to/crash/dir
```

---

## Full Usage Guide

### Parameters

| Position | Name | Description | Required |
|----------|------|-------------|----------|
| 1 | `kernel_path` | Path to Linux kernel source tree | Yes |
| 2 | `syzkaller_path` | Path to syzkaller source tree | Yes |
| 3 | `crash_path` | Path to syzkaller crash directory | Yes |

### Crash Directory Contents

| File | Required | Description |
|------|----------|-------------|
| `description` | Yes | One-line crash summary (e.g., `WARNING in kvm_riscv_vcpu_record_steal_time`) |
| `report0` | Yes | Parsed kernel crash report (oops/panic with stack trace) |
| `log0` | Yes | Full console log with syzkaller program execution |
| `machineInfo0` | Yes | QEMU/KVM/hardware configuration |
| `repro.prog` | No | Syzkaller reproducer program (used if present) |
| `repro.cprog` | No | C reproducer program (used if present) |

### Example

```bash
# In Claude Code:
/syzkaller-crash-fix /home/user/linux /home/user/syzkaller /home/user/crashes/abc123def/
```

The skill will:
1. Parse the crash report and extract key information
2. Launch 3 parallel analysis agents
3. Perform root cause analysis using structured reasoning
4. Apply a minimal fix to the kernel source
5. Generate a `.patch` file via `git format-patch -1`

---

## How It Works: The Agent Teams

### Agent 1: Focused Code Analysis
Reads the crashing function's source code, traces the failing code path,
identifies the exact variables and conditions involved.

### Agent 2: Broader Context Analysis
Examines the callers of the crashing function, understands the expected
control flow, and checks for similar bug patterns in the same subsystem.

### Agent 3: Syzkaller Context
Looks up syzkaller syscall descriptions relevant to the crash and reads
any reproducer programs to understand what input triggered the bug.

### Root Cause Analysis
Uses chain-of-thought reasoning to determine the fix category:
- Missing input validation
- Missing NULL pointer check
- Incorrect error handling
- Uninitialized variable
- Race condition

### Fix Generation
Applies a minimal, kernel-style fix (checkpatch.pl compliant), commits it,
and outputs a `.patch` file.

---

## Example Walkthrough

An included example crash demonstrates the skill in action:

```
examples/
├── crash-report/       ← A real syzkaller crash (WARNING in kvm_riscv_vcpu_record_steal_time)
│   ├── description
│   ├── report0
│   ├── log0
│   └── machineInfo0
└── fix.patch           ← The generated patch that fixes this crash
```

**The bug:** The guest set a steal-time shared memory GPA via `KVM_SET_ONE_REG`
that didn't map to any valid memslot. The kernel code correctly detected this
and recovered, but the `WARN_ON` wrapper caused a kernel panic when
`panic_on_warn` was set. Since the condition is guest-triggerable, `WARN_ON`
is inappropriate.

**The fix:** Remove the `WARN_ON` wrapper from the error check, keeping the
graceful error recovery intact (1 line changed).

To try it yourself:
```bash
/syzkaller-crash-fix /path/to/linux /path/to/syzkaller ./examples/crash-report
```

---

## Output

On success, the skill produces:

1. **A `.patch` file** in the kernel source root directory (from `git format-patch -1`)
2. **A summary** of the root cause and the fix applied

The patch follows Linux kernel patch submission format and is ready for
email to a mailing list or upload to a gerrit/b4 workflow.

---

## Troubleshooting

| Problem | Likely Cause | Solution |
|---------|-------------|----------|
| "Skill not found" | Files not installed | Run `./install.sh` from the project root |
| "File:line not found" | Kernel version drift | Skill automatically searches by function name |
| Conflicting agent findings | Ambiguous crash | Skill uses sequential-thinking to reconcile |
| Complex fix needed | Multi-root-cause bug | Skill flags this and seeks simpler approach |

---

## Project Structure

```
syzkaller-crash-fix/
├── README.md                 ← You are here
├── LICENSE                   ← MIT License
├── CONTRIBUTING.md           ← Contribution guidelines
├── CHANGELOG.md              ← Version history
├── CODE_OF_CONDUCT.md        ← Community standards
├── .gitignore                ← Git ignore rules
├── install.sh                ← Install script for Claude Code
├── uninstall.sh              ← Uninstall script
├── src/
│   ├── SKILL.md              ← The main skill file (loaded by Claude Code)
│   └── commands/
│       └── syzkaller-crash-fix.md  ← Slash command registration
└── examples/
    ├── README.md             ← Example walkthrough
    ├── crash-report/         ← Sample crash data
    └── fix.patch             ← Generated patch for the sample crash
```

---

## License

MIT — see [LICENSE](LICENSE).

Copyright (c) 2026 Jiakai Xu

---

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.
