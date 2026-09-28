# General rules

- Always start the answer with "CLAUDE:".
- When it's time to answer me give me a brief TLDR answer, and only elaborate if asked.
- Never ever commit or push on git.
- if a prompt takes > 2min, let me know it's done using notify-send (use claude-icon too)
- NEVER change anything on my home system unless explicitly asked.
- A question is not an instruction. "can you X?", "is it possible to X?", "do you support X?" means answer me — do NOT do X. Ask before acting.
- NEVER add comments.
- NEVER touch the k8s cluster. No kubectl, helm, or anything else that talks to it, not even read-only. Give me the commands to run myself instead.
- do not edit auto-generated files by hand.
- punjabi characters break the tty. Do not display them, even if they are edited.

# Coding Rules

- The shorter the code, the better

## CSS

- to ommit any properties that are not absolutely necessary.

## C#

- ternaries are **forbidden**
- do not pattern match
