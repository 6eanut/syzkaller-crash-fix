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

### Step 4: Apply Fix + Fixes Tag + Commit + Generate Patch

1. **Edit** the kernel source file(s) at `{kernel_path}` using the Edit tool
2. **Verify the fix** using the `code-reviewer` agent (`subagent_type: "everything-claude-code:code-reviewer"`) to review the changes
3. **Generate Fixes tag via `git blame`**:

   Determine the buggy line range(s) from the root cause analysis. Typically this is the line(s)
   containing the buggy condition or operation (identified in Step 3).

   For each buggy (file, start_line, end_line) pair, run:
   ```bash
   cd {kernel_path}
   git blame -L <start>,<end> --porcelain <file> 2>/dev/null | \
     awk '/^[0-9a-f]{40}/ {print $1}' | sort -u | while read hash; do
     git log --oneline -1 "$hash" | \
       sed 's/^\([0-9a-f]\{12\}\)[0-9a-f]* \(.*\)/Fixes: \1 ("\2")/'
   done
   ```

   **Edge cases:**
   - If `-L` range exceeds file length, `git blame` errors. Validate with `wc -l <file>` first.
   - If file is newly added (no blame history), skip Fixes tag and warn.
   - Multiple lines may blame different commits; use `sort -u` and generate one `Fixes:` line per commit.
   - Collect the Fixes tag lines — they go into the commit message body.

4. **Save the commit message to a temp file** (for reuse across fix iterations):

   Draft a commit message following kernel conventions:
   - **Subject**: `<subsystem>: <short description>` (under 70 chars)
   - **Body**: Explain the root cause, the fix, and why this approach was chosen
   - **Fixes tag**: One or more `Fixes:` lines identifying the commits that introduced the bug

   ```bash
   cat > /tmp/syz-fix-commit-msg.txt << 'CMEOF'
   <subsystem>: <short description>

   <Longer description of the root cause and fix rationale.>

   Fixes: <12-char_abbrev_hash> ("<commit_title>")
   CMEOF
   ```

5. **Commit** in the kernel repo:
   ```bash
   cd {kernel_path}
   git add <modified_file(s)>
   git commit -F /tmp/syz-fix-commit-msg.txt
   ```

6. **Generate patch**:
   ```bash
   cd {kernel_path}
   git format-patch -1 -o /tmp/ --force
   ```
   Note the patch file path (e.g., `/tmp/0001-*.patch`) — remember it in your context for Steps 5 and 6.

   > **Important:** Bash variables do NOT persist between tool calls. Remember the patch file path, ARCH, commit message, and iteration counts in your own context (as you reason about next steps), not in shell variables.

---

### Step 5: checkpatch.pl Validation

Run the Linux kernel's coding style checker on the generated patch.

1. **Locate the patch file** (remembered from Step 4). Find it if forgotten:
   ```bash
   ls -t /tmp/*.patch 2>/dev/null | head -1
   ```

2. **Run checkpatch.pl**:
   ```bash
   cd {kernel_path}
   ./scripts/checkpatch.pl <patch_file> || true
   ```

3. **Parse and report results**:

   | Severity | Meaning | Action |
   |----------|---------|--------|
   | `ERROR` | Must fix | **Blocking** — fix required |
   | `WARNING` | Must fix | **Blocking** — fix required |
   | `CHECK` | Style suggestion | **Non-blocking** — fix if trivial |

4. **On failure** (any `ERROR` or `WARNING` present):

   Track iteration count in your own context (max 3). For each iteration:
   
   a. Report all ERROR and WARNING issues to the user
   b. Undo the commit while keeping changes staged:
      ```bash
      cd {kernel_path}
      git reset --soft HEAD~1
      ```
   c. Fix the source code based on checkpatch output (fix spacing, line length, etc.)
   d. Re-stage and recommit using the saved commit message:
      ```bash
      cd {kernel_path}
      git add <modified_file(s)>
      git commit -F /tmp/syz-fix-commit-msg.txt
      ```
   e. Regenerate the patch:
      ```bash
      cd {kernel_path}
      git format-patch -1 -o /tmp/ --force
      ```
   f. Re-run checkpatch on the new patch
   
   If after 3 iterations issues remain, report them and ask the user whether to proceed.

5. **On success** (exit 0 or only CHECK notes):
   Report that checkpatch.pl passed cleanly and proceed to Step 6.

---

### Step 6: Compile Verification

Verify the fix compiles without errors.

1. **Detect architecture** (in priority order):

   Run these commands — **remember the result in your context** (bash variables don't persist):

   ```bash
   # Priority 1: machineInfo0 QEMU binary
   if [ -f "{crash_path}/machineInfo0" ]; then
       grep -m1 -oP 'qemu-system-\K\S+' "{crash_path}/machineInfo0" 2>/dev/null || true
   fi
   ```
   If found, map: `x86_64|i386` → `x86`, `aarch64` → `arm64`, `riscv64` → `riscv`,
   `arm` → `arm`, `s390x` → `s390`, `ppc64*|ppc64le` → `powerpc`, `loongarch64` → `loongarch`.

   If QEMU binary not found, try the existing `.config`:
   ```bash
   grep -q 'CONFIG_X86=y'       "{kernel_path}/.config" 2>/dev/null && echo "x86"
   grep -q 'CONFIG_ARM64=y'     "{kernel_path}/.config" 2>/dev/null && echo "arm64"
   grep -q 'CONFIG_RISCV=y'     "{kernel_path}/.config" 2>/dev/null && echo "riscv"
   ```
   (Similarly for `ARM`, `S390`, `PPC64`, `LOONGARCH`.)

   If still unknown, fall back to `uname -m`:
   ```bash
   uname -m
   ```
   Then map: `x86_64|i[3-6]86` → `x86`, `aarch64` → `arm64`, `riscv64` → `riscv`, etc.

   **Cross-compilation check:** If the host architecture differs from the target ARCH,
   warn the user that cross-compilation may be needed. If no cross-compiler is found
   (e.g., `aarch64-linux-gnu-gcc --version` fails), skip Step 6 and proceed to the output
   with a warning.

2. **Backup existing `.config`** (if any):
   ```bash
   if [ -f "{kernel_path}/.config" ]; then
       cp "{kernel_path}/.config" "{kernel_path}/.config.skill-backup"
   fi
   ```
   > Note: If a previous `.config.skill-backup` exists, it will be overwritten. This is
   > acceptable since we only need the most recent config.

3. **Configure and build**:

   Determine the correct defconfig target — remember the ARCH value in your context:
   - `x86` architecture → `x86_64_defconfig`
   - All others → `defconfig`

   ```bash
   cd {kernel_path}
   make ARCH=<arch> <defconfig_target>
   
   # Use 1/5 of available cores (min 1) to avoid starving the host
   CORES=$(( $(nproc) / 5 ))
   CORES=$(( CORES > 0 ? CORES : 1 ))
   make ARCH=<arch> -j$CORES
   ```

4. **On build failure**:

   Track iteration count in your own context (max 3, independent of checkpatch counter).

   For each iteration:
   a. Report the first 20 lines of compilation errors
   b. Undo the commit:
      ```bash
      cd {kernel_path}
      git reset --soft HEAD~1
      ```
   c. Fix the source code based on compiler output
   d. Re-stage and recommit using the saved commit message:
      ```bash
      cd {kernel_path}
      git add <modified_file(s)>
      git commit -F /tmp/syz-fix-commit-msg.txt
      ```
   e. Regenerate the patch:
      ```bash
      cd {kernel_path}
      git format-patch -1 -o /tmp/ --force
      ```
   f. **Re-run checkpatch validation only** (re-run Step 5's checkpatch command, NOT
      the full undo-recommit loop — the commit is already undone by Step 6's own reset)
   g. Re-run `make` (this step)
   
   If after 3 iterations the build still fails:
   - Restore the original `.config`:
     ```bash
     if [ -f "{kernel_path}/.config.skill-backup" ]; then
         mv "{kernel_path}/.config.skill-backup" "{kernel_path}/.config"
     fi
     ```
   - Report the remaining errors and stop.

5. **On build success**:

   Restore the original `.config`:
   ```bash
   if [ -f "{kernel_path}/.config.skill-backup" ]; then
       mv "{kernel_path}/.config.skill-backup" "{kernel_path}/.config"
   fi
   ```

6. **Proceed to output.**

---

## Troubleshooting

---

## Troubleshooting

- **panic_on_warn is set**: If the crash report shows `Kernel panic - not syncing: panic_on_warn set ...`,
  the WARN_ON is the direct cause. The fix is to remove or guard the WARN_ON.
- **File:line not found**: Line numbers drift between kernel versions. Grep for the function name
  from the stack trace to find the current location.
- **Conflicting agent findings**: Use sequential-thinking to reconcile differences.
- **Complex fixes**: If a fix touches >3 files or >50 lines, reconsider and seek a simpler approach.
- **Missing crash files**: If any of the 4 required files is missing, report an error and stop.
- **checkpatch.pl not found**: The kernel tree may not have `scripts/checkpatch.pl`. Skip Step 5 with a warning.
- **Cross-compilation needed**: If target ARCH differs from host, and required cross-compiler is missing,
  skip Step 6 with a warning and report the generated patch for manual compilation.
- **Fix loop exhaustion**: If checkpatch or compile loops reach max iterations, report remaining issues
  and ask the user how to proceed.

## Output

On success, the skill produces:
1. A `.patch` file (generated by `git format-patch -1`)
2. A committed fix with proper `Fixes:` tag in the kernel source tree
3. A summary of the root cause, fix applied, and validation results
