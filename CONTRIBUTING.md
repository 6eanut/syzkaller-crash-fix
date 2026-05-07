# Contributing to syzkaller-crash-fix

We welcome contributions! This document outlines the guidelines for contributing to this project.

## Code of Conduct

By participating, you agree to uphold our [Code of Conduct](CODE_OF_CONDUCT.md).

## How to Contribute

### Reporting Bugs

Open an issue with:
- A clear description of the problem
- Steps to reproduce
- Expected vs actual behavior
- Claude Code version and environment details

### Suggesting Enhancements

Open an issue with:
- A clear description of the proposed feature
- The motivation / use case
- Any relevant examples or references

### Submitting Pull Requests

1. **Fork** the repository
2. **Create a feature branch** (`git checkout -b feature/my-feature`)
3. **Make your changes** following the guidelines below
4. **Test your changes**:
   - Run `./install.sh --force` to test installation
   - Run `./uninstall.sh --yes` to test uninstallation
   - Verify the skill loads correctly in Claude Code
5. **Commit** with a clear message
6. **Push** to your fork
7. **Open a Pull Request**

## Development Guidelines

### Skill Development

- The main skill file is `src/SKILL.md`. It must have valid YAML frontmatter.
- The slash command registration is `src/commands/syzkaller-crash-fix.md`.
- Both files must be kept in sync — the command file delegates to the skill via `Skill()`.
- All agent subagent types must use valid types (e.g., `Explore`, `everything-claude-code:code-reviewer`).

### Script Changes

- `install.sh` and `uninstall.sh` must be POSIX-compatible (test with `shellcheck`).
- Both scripts must support `--help` and `--force`/`--yes` flags.
- Default behavior must be safe (interactive, no overwrites without `--force`).

### Documentation

- Update `README.md` when adding features or changing workflows.
- Update `CHANGELOG.md` for each release.
- Example crash data in `examples/` should be real syzkaller crashes with clear attribution.

## Review Process

All submissions require review. We use Claude Code's built-in agents for consistency:

- **Code review**: Use `everything-claude-code:code-reviewer` agent
- **Security review**: Use `everything-claude-code:security-reviewer` agent for scripts

## Release Process

1. Update `CHANGELOG.md`
2. Create a git tag: `git tag v<major>.<minor>.<patch>`
3. Push tag: `git push origin v<major>.<minor>.<patch>`
4. Create a GitHub Release from the tag

## Questions?

Open a discussion or issue — we're happy to help!
