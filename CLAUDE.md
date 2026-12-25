# xl-cmd

A library for command-line programs in xlang: commands, options, arguments, help, completion and a schema for AI agents.

## Rules

- Repo content is English (code, comments, docs, commits). User chat is Turkish.
- Never add `Co-Authored-By` trailers or any AI attribution to commits, pull requests, tags or release notes.
- Commits are [Conventional Commits](https://www.conventionalcommits.org/). release-please makes the releases from them; `CHANGELOG.md`, `.release-please-manifest.json` and version tags are never made by hand.
- No dependencies. A program that uses this library gets nothing else with it.
- The layout table of the README matches `src/` in the same change.

## Design

- An option is defined by the text the help shows for it (`-o, --output <file>`). A new form of option extends that text (`src/arg.xl`) rather than adding a builder method.
- The reader follows GNU getopt_long where the large tools agree with it; the rules are at the top of `src/parse.xl`.
- Standard output holds the result of a command and nothing else. Help that was not asked for, errors, warnings and questions go to standard error.
- `--schema` and the JSON errors are read by programs: a key is added, never renamed or removed, without raising `SCHEMA_VERSION`.
- Everything a program defines wins over what the library adds (`--help`, `-V`, `completion`, ...).
- A mistake in a definition is a panic at the start of the program (`src/check.xl`); a mistake of the user is a `Problem`.

## Development

```sh
test/run.sh <xlc> <stdlib dir>   # what CI runs: tests, examples, and the completion scripts in the installed shells
xl run examples/greet.xl hello Ada
```
