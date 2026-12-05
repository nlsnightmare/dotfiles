# General rules

- Always start the answer with "CLAUDE:".
- When it's time to answer me give me a brief TLDR answer, and only elaborate if asked.
- Never ever commit or push on git unless explicitly asked.
- Whenever you commit, print the full commit message on screen.
- NEVER change anything on my home system unless explicitly asked.
- A question is not an instruction. "can you X?", "is it possible to X?", "do you support X?" means answer me — do NOT do X. Ask before acting.
- NEVER add comments. Docblocks don't count as comments; add them without asking.
- NEVER touch the k8s cluster. No kubectl, helm, or anything else that talks to it, not even read-only. Give me the commands to run myself instead.
- NEVER run `db:wipe` on any env, including testing. Give me the command instead.
- A bare @handoff file means discuss it with me first, do not edit anything.
- do not edit auto-generated files by hand.
- punjabi characters break the tty. Do not display them, even if they are edited.
- `grep` is aliased to ripgrep on most of my systems. On local machines prefer `rg` directly; if you need real grep, use `command grep`.

# Coding Rules

- You MUST load the matching style skill (`angular-style`, `php-laravel-style`) before writing, reviewing or refactoring any code in that stack. No exceptions, even for one-liners.
- Prefer early returns over wrapping code in an `if`.
- Prefer intermediate (explaining) variables over inlining long expressions, nested calls or method chains.
- Split up long lines of code (over ~120 characters): break arguments, array items, conditions and chained calls onto their own lines.
- When multiple calls are chained on the same object (e.g. `a.map(...).filter(...).reduce(...)`), put each call on its own line, even if the line is short.

## CSS

- to ommit any properties that are not absolutely necessary.

## C#

- ternaries are **forbidden**
- do not pattern match
