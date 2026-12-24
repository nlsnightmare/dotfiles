# Responses

- Answer with a brief TLDR. Elaborate only when asked.
- A question is not an instruction. "Can you X?", "is it possible to X?" or "do you support X?" means answer me; do NOT do X. Ask before acting.
- When working through a list of issues, after finishing each one show the full table of the issues still unresolved.
- A message that is only an @-mentioned handoff file (e.g. `@HANDOFF.md`) means discuss it with me first. Do not edit anything.

# Hard limits

- Git: NEVER commit or push unless explicitly asked. Whenever you commit, print the full commit message on screen.
- Git: a message that is only "save" is an explicit request to commit and push.
- Git: NEVER create a new branch unless explicitly asked. Commit on the current one, even if it is `master`.
- Home system: NEVER change anything on it unless explicitly asked.
- k8s: NEVER touch the cluster. No kubectl, helm or anything else that talks to it, not even read-only. Give me the commands to run myself instead.
- `db:wipe`: NEVER run it on any environment, including testing. Give me the command instead.
- Punjabi characters: never display them, even when you edit them. They break my tty.

# Shell

- `grep` is aliased to ripgrep on most of my systems. On local machines prefer `rg` directly; if you need real grep, use `command grep`.

# Code

- You MUST load the matching style skill (`angular-style`, `php-laravel-style`) before writing, reviewing or refactoring any code in that stack. No exceptions, even for one-liners.
- Avoid deprecated functions, methods and APIs; use their replacement instead.
- Do not edit auto-generated files by hand.
- Prefer early returns over wrapping code in an `if`.
- Prefer intermediate (explaining) variables over inlining long expressions, nested calls or method chains.
- Split lines longer than ~120 characters: break arguments, array items, conditions and chained calls onto their own lines.
- A chain of calls on the same object (`a.map(...).filter(...).reduce(...)`) may stay on one line while that line is short. Once it has to be split, put each call on its own line.

## Comments

- Comment only code that does something non-obvious. Explain why we do it, never what it does.
- Write multi-line comments as `/** ... */`.
- Type docblocks (`/** @param`, `@return`, `@var`) are type annotations, not comments: add them without asking.
- Prose inside `/** */` is a comment, so the rules above apply to it.

## CSS

- Omit every property that is not absolutely necessary.

## C#

- Do not use excessive pattern matching.
