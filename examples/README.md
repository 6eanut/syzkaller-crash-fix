# Example: WARNING in kvm_riscv_vcpu_record_steal_time

This directory contains a real syzkaller crash report and the kernel patch
generated to fix it. Use it to test the `syzkaller-crash-fix` skill or to
understand the workflow.

## Crash Summary

- **Type:** `WARNING` (kernel warning)
- **Function:** `kvm_riscv_vcpu_record_steal_time`
- **File:** `arch/riscv/kvm/vcpu_sbi_sta.c`
- **Trigger:** Guest sets invalid steal-time shared memory GPA via `KVM_SET_ONE_REG`
- **Impact:** Kernel panic when `panic_on_warn=1`

## Directory Contents

| File | Source | Description |
|------|--------|-------------|
| `crash-report/description` | Syzkaller | One-line crash summary |
| `crash-report/report0` | Syzkaller | Full kernel crash report with stack trace |
| `crash-report/log0` | Syzkaller | Console log with syzkaller program execution |
| `crash-report/machineInfo0` | Syzkaller | QEMU/KVM configuration |
| `fix.patch` | Generated | The kernel patch that fixes this crash |

## Root Cause

The guest set a steal-time shared memory GPA (Guest Physical Address) via
`KVM_SET_ONE_REG` that doesn't correspond to any valid memslot. The kernel's
`kvm_riscv_vcpu_record_steal_time()` function correctly detected this via
`kvm_is_error_hva()` and reset `shmem` to `INVALID_GPA` — all correct error
handling. However, the check was wrapped in `WARN_ON()`, which:

1. Dumps a kernel warning with stack trace
2. If `panic_on_warn=1` (common in syzkaller testing), triggers a kernel panic

Since the condition is **guest-triggerable** (userspace can set any GPA via
`KVM_SET_ONE_REG` — the kernel only validates alignment, not memslot membership),
`WARN_ON` is inappropriate here.

## The Fix

A one-line change: remove the `WARN_ON` wrapper, keeping the existing graceful
error recovery (`if (kvm_is_error_hva(hva)) { shmem = INVALID_GPA; return; }`).

This matches the pattern used by:
- Other RISC-V KVM code (`vcpu_sbi_system.c`, `vcpu_exit.c`)
- The arm64 steal-time analog (`arch/arm64/kvm/pvtime.c`)

## Using This Example

```bash
# In Claude Code:
/syzkaller-crash-fix /path/to/linux /path/to/syzkaller ./crash-report
```

The skill should analyze the crash files, identify the same root cause,
and produce an equivalent patch.
