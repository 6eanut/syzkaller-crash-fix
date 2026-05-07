---
name: syzkaller-crash-fix
description: Analyze a syzkaller crash report and generate a kernel patch using agent teams
allowed-tools:
  - Bash
  - Read
  - Write
  - Edit
  - Agent
  - Grep
  - Glob
origin: https://github.com/jiakai-linux/syzkaller-crash-fix
license: GPL-2.0
---

# Syzkaller Crash Fix Skill

This skill automates the complete workflow of analyzing a syzkaller crash report
and generating a Linux kernel patch to fix it. It uses **parallel agent teams**
for simultaneous analysis and a structured root-cause investigation.

## Parameters

Three positional arguments, all required:

| # | Name | Description | Example |
|---|------|-------------|---------|
| 1 | `kernel_path` | Path to Linux kernel source tree | `/home/user/linux` |
| 2 | `syzkaller_path` | Path to syzkaller source tree | `/home/user/syzkaller` |
| 3 | `crash_path` | Path to syzkaller crash directory | `/home/user/crashes/<hash>/` |

### Required Crash Directory Files

| File | Description |
|------|-------------|
| `description` | One-line crash summary (e.g., `WARNING in kvm_riscv_vcpu_record_steal_time`) |
| `report0` | Parsed kernel crash report (oops/panic with stack trace) |
| `log0` | Full console log with syzkaller program execution |
| `machineInfo0` | QEMU/KVM/hardware configuration |

Optional files like `repro.prog` or `repro.cprog` are used if present.

---

## Workflow

### Step 1: Parse Crash Report (Sequential)

Read the 4 required crash files and extract key information:

1. **Read `crash_path/description`** — one-line crash summary
2. **Read `crash_path/report0`** — kernel oops with:
   - The `WARNING: file:line at function+offset` line
   - Full stack trace with file:line references
   - Register dump
   - `Kernel panic - not syncing` if panic_on_warn is set
3. **Read `crash_path/log0`** — syzkaller execution log showing:
   - Programs executed before the crash
   - System call sequences with parameters
   - Timestamps and execution order
4. **Read `crash_path/machineInfo0`** — environment context (QEMU version, CPU, KVM config)

**Extract and record:**
- Crash type: `WARNING` / `BUG` / `Kernel panic` / `Oops` / `SYZFAIL`
- Source file and line number (e.g., `arch/riscv/kvm/vcpu_sbi_sta.c:49`)
- Crashing function name
- Full stack trace frames (each with function, file, line)
- Key register values
- The `<<<<<<<<<<<<<<< tail report >>>>>>>>>>>>>>>` section for additional context

> **Important:** Focus primarily on `report0`. `log0` provides execution context (what syscalls led to the crash) but is secondary for root cause analysis. `machineInfo0` is for background only.

---

### Step 2: Launch Parallel Analysis Agents

Launch **3 agents in parallel** to simultaneously analyze different aspects:

#### Agent 1: Focused Code Analysis (Explore)
**Goal:** Read the crashing function's source code and trace the buggy path.

```
Search the kernel source at {kernel_path} for:
1. Find the file:line identified in Step 1 (e.g., arch/riscv/kvm/vcpu_sbi_sta.c:49).
   If the file:line doesn't exist (e.g., line numbers drifted), grep for the function
   name from the stack trace to find the current location.
2. Read the full function containing this line
3. Read the entire file to understand the function's context
4. Trace: what code path leads to the failing condition?
5. Identify: what data/variables are involved? What are their expected vs actual values?
6. Report: the precise root cause mechanism
```

Be very thorough. Read the complete function, its callers, and any relevant data structures.

#### Agent 2: Broader Context Analysis (Explore)
**Goal:** Understand the subsystem, callers, and expected behavior.

```
Search the kernel source at {kernel_path} for:
1. Find the crashing function's callers (from the stack trace)
2. Read the caller code (e.g., kvm_arch_vcpu_ioctl_run in vcpu.c)
3. Understand the expected control flow and what precondition was violated
4. Check for similar bug patterns in the same subsystem
5. If the crash involves a specific KVM feature (steal time, SBI, etc.),
   read related documentation or comments
6. Report: how the code SHOULD behave vs what went wrong
```

#### Agent 3: Syzkaller Context (Explore)
**Goal:** Check syzkaller syscall descriptions relevant to the crash.

```
Search the syzkaller source at {syzkaller_path} for:
1. Find syscall descriptions related to the crashing subsystem
2. Look for any .syzlang or .txt files describing relevant ioctls or system calls
3. If log0 contains reproducer info (executing program N), check if a
   repro.prog or repro.cprog exists in the crash directory
4. Report: what syzkaller programs can trigger this code path
```

If `repro.prog` or `repro.cprog` exists in `crash_path`, read those too.

---

### Step 3: Root Cause Analysis & Fix Design

Collect all findings from the 3 agents. Use **sequential-thinking** to reason:

```
Thought 1: What is the crash type? (WARNING / BUG / NULL deref / etc.)
Thought 2: What is the exact failing condition? (What assertion/check failed?)
Thought 3: What input or state leads to this condition being reached?
Thought 4: Is this a missing check, a logic error, or a race condition?
Thought 5: What is the minimal fix?

Common fix categories for KVM bugs:
- Missing input validation (e.g., unchecked user-provided value)
- Missing NULL pointer check
- Incorrect bounds check
- Missing lock or incorrect locking order
- Use-after-free / missing reference count
- Incorrect error handling / missing error return
- Uninitialized variable
```

**Design the fix:**
- It MUST be minimal — fix the specific bug, refactor nothing else
- It MUST follow kernel coding style (checkpatch.pl compatible)
- It MUST handle the error case gracefully (return -EINVAL, NULL check, etc.)
- For WARNING-type crashes: the fix is often adding a missing validation or guard
- For guest-triggerable WARN_ON: remove the WARN_ON wrapper, keep the error handling
- Document the fix rationale clearly

---

### Step 4: Apply Fix & Generate Patch

1. **Edit** the kernel source file(s) at `{kernel_path}` using the Edit tool
2. **Verify the fix** using the `code-reviewer` agent (`subagent_type: "everything-claude-code:code-reviewer"`) to review the changes
3. **Commit** in the kernel repo:
   ```bash
   cd {kernel_path}
   git add <modified_file>
   git commit -m "<descriptive message>"
   ```
4. **Generate patch**:
   ```bash
   cd {kernel_path}
   git format-patch -1
   ```
5. **Report results**: Print the patch file path, the commit summary, and a brief explanation of the fix

---

## Troubleshooting

- **panic_on_warn is set**: If the crash report shows `Kernel panic - not syncing: panic_on_warn set ...`,
  the WARN_ON is the direct cause. The fix is to remove or guard the WARN_ON.
- **File:line not found**: Line numbers drift between kernel versions. Grep for the function name
  from the stack trace to find the current location.
- **Conflicting agent findings**: Use sequential-thinking to reconcile differences.
- **Complex fixes**: If a fix touches >3 files or >50 lines, reconsider and seek a simpler approach.
- **Missing crash files**: If any of the 4 required files is missing, report an error and stop.

## Output

On success, the skill produces:
1. A `.patch` file in the kernel source root (from `git format-patch -1`)
2. A summary of the root cause and the fix applied
