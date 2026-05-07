# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-05-07

### Added

- Initial release of syzkaller-crash-fix skill
- Three-agent parallel analysis workflow:
  - Focused Code Analysis agent
  - Broader Context Analysis agent
  - Syzkaller Context Analysis agent
- Structured root cause analysis with sequential thinking
- Automatic patch generation via `git format-patch -1`
- Code review verification using `code-reviewer` agent
- Install/uninstall scripts for Claude Code integration
- Slash command registration (`/syzkaller-crash-fix`)
- Example crash report with generated fix patch
- Full documentation: README, CONTRIBUTING, CODE_OF_CONDUCT, LICENSE
- Verified against real syzkaller crash: `WARNING in kvm_riscv_vcpu_record_steal_time`
