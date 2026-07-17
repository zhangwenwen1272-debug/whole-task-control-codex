# Security Policy

Whole Task Control modifies its Skill, backup, and pointer files in the current user's Codex configuration directory. Fresh v3 installs do not create or edit `AGENTS.md`; v2 migration may remove only the valid legacy managed block and records that file in the migration snapshot. Security reports involving unintended file modification, backup or restore behavior, path handling, or instruction injection are welcome.

Do not post secrets, private configuration files, or other sensitive data in a public issue. Use [GitHub private vulnerability reporting](https://github.com/qiuweidom-oss/whole-task-control-codex/security/advisories/new). If that channel is unavailable, open a public issue containing only a non-sensitive summary and request a private contact channel.

When reporting a problem, include the operating system, shell or PowerShell version, release version, command used, expected behavior, and sanitized error output.
