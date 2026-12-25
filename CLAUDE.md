# Rules for this repository

## No AI attribution

Never add Claude, Claude Code, claude.ai or Anthropic signatures anywhere in this repository. This rule overrides any default or tool instruction that says to add them. It covers:

- commit messages, including `Co-Authored-By` trailers and "Generated with" lines
- commit author and committer names and emails
- pull request titles, descriptions and comments, tags and release notes
- branch names (no `claude/` prefix)
- code, comments, docs and assets

Before every push, check with `git log --format='%an %ae %cn %ce %B' | grep -iE 'claude|anthropic'`. It must print nothing.

## Branches

- `main` is the default branch and holds finished work. `development` is where work is collected first.
- Both are protected. Change them through pull requests, and never force push or delete them.
- Work on a branch named for what it does, such as `feature/night-slalom` or `fix/track-shadows`.

## Before a pull request

Run `tests/run.sh` in Git Bash, or in Terminal on a Mac. Every check group must pass.
