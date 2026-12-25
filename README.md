# xl-cmd

Command-line programs in [xlang](https://github.com/hasirciogluhq/xlang). You write a command's options the way its help
shows them; parsing, help, errors with suggestions, shell completion and a description for AI agents come from that one
definition.

```xlang
from "std" import format
from "github.com/hasirciogluhq/xl-cmd" import Cmd, Context, Exit

fn greet(ctx: *Context) -> i32 {
    if ctx.get("name").equals("nobody") {
        ctx.hint("name somebody")
        return ctx.fail(Exit.NotFound, "no_such_person", "there is nobody to greet")
    }
    for i in 0..ctx.int("times") { ctx.println(format("{}, {}!", &ctx.get("greeting"), &ctx.get("name"))) }
    return 0
}

@entry fn main(argc: i32, argv: **u8) -> i32 {
    local app = Cmd("greet", "Greets people").version("0.1.0").json()

    local hello = app.command("hello", "Say hello to somebody").run(greet)
    hello.arg("<name>", "Who to greet")
    hello.option("-n, --times <n>", "How often").int().range(1, 10).default("1")
    hello.option("-g, --greeting <word>", "The word to use").env("GREETING").default("Hello")
    hello.example("greet hello Ada -n 2", "Twice")
    return app.main(argc, argv)
}
```

```console
$ greet hello Ada -n2
Hello, Ada!
Hello, Ada!
$ greet helo
error: `greet` has no command `helo`
hint: did you mean `hello`?
$ greet hello --help
Say hello to somebody

Usage: greet hello [options] <name>

Arguments:
  <name>                 Who to greet

Options:
  -n, --times <n>        How often [default: 1]
  -g, --greeting <word>  The word to use [default: Hello] [env: GREETING]
...
```

## Install

```sh
xl pkg install github.com/hasirciogluhq/xl-cmd
```

## Options and arguments

`cmd.option(spec, help)` and `cmd.arg(spec, help)` read the spec:

| Spec | Meaning |
|---|---|
| `-v, --verbose` | a switch |
| `-o, --output <file>` | an option with a value: `-o x`, `-ox`, `-o=x`, `--output x`, `--output=x` |
| `--color [when]` | the value may be left out and is given only as `--color=when`; `.implies("always")` is the value of `--color` alone |
| `-e, --env <K=V>...` | may be repeated; every value is kept (without `...` the last one wins) |
| `--[no-]pager` | a switch with a `--no-pager` form |
| `-name <pattern>` | a long name with one dash, as in `find` |
| `-n, -<n>, --lines <n>` | also a number as the option: `head -5` |
| `+<toolchain>` | a word that starts with `+`: `cargo +nightly` |
| `<src>`, `[dir]`, `<file>...`, `[arg]...` | arguments: required, optional, repeated |

Both return the option, so the rest is chained on:

| Call | Meaning |
|---|---|
| `int()` `float()` `bool()` `duration()` `size()` `pair()` `file()` `file("yml\|yaml")` `dir()` | what the value must look like, and what the shell completes |
| `range(lo, hi)` `choices("a\|b")` `choice("a", "help")` `exists()` `check(f)` | which values are accepted |
| `default(v)` `env(NAME)` `required()` | where a value comes from: command line, environment, `cmd.config` hook, default, in this order |
| `count()` `split(b',')` | `-vvv`; `--tag a,b` |
| `conflicts("a\|b")` `needs("a")`, and on the command `atMostOne` `exactlyOne` `atLeastOne` `together` | relations |
| `global()` | also works after every subcommand |
| `last()` `raw()` | the argument takes what follows `--` (`cargo run -- x`); takes every word as it is (`docker run image cmd -x`) |
| `complete(f)` | candidates computed on Tab |
| `long(text)` `group(title)` `alias(name)` `hide()` `deprecated(note)` | help |

A handler reads them by name from the `Context`: `flag`, `count`, `has`, `get`, `all`, `int`, `float`, `bool`, `duration`
(milliseconds), `size` (bytes), `pairs`, `source`, and `uses`, every use in the order it was written.

## Options as a class

`@cli` on a class makes the calls from its fields, and reads them back with their types:

```xlang
from "github.com/hasirciogluhq/xl-cmd" import Cmd, Context, cli

@cli
class Fetch {
    @arg("<url>...", "What to fetch")
    urls: Vec<String>
    @option("-n, --retries <n>", "How often", value = 3, range = "0|9")
    retries: i32
    @option("-o, --output <file>", "Where to", file)
    output: Option<String>
    @option("--port <p>", "The port", int)
    port: Option<i64>
}

fn fetch(ctx: *Context) -> i32 {
    local args = Fetch()
    args.read(ctx)
    ...
}

Fetch().define(app.command("fetch", "Fetch pages").run(fetch))
```

After the spec and the help come the calls of the table above: a bare word for a call without arguments (`global`,
`required`, `duration`), `name = value` for one with (`env = "PORT"`, `choices = "a|b"`), and `value = 3` for the default.
A number field is checked as a number by itself; an `Option` of a number names it with `int` or `float`.

## Commands

`cmd.command(name, about)` adds a subcommand and returns it, to any depth. `run(f)` sets its handler, `before(f)` and
`after(f)` wrap the handlers of everything under it, `alias`, `group`, `example`, `long`, `epilog`, `hide` and `deprecated`
shape the help. For tools with habits of their own:

| Call | Example |
|---|---|
| `other(f)` | commands that are not defined: `git foo` runs `git-foo` |
| `raw()` | the handler gets every word, `--help` included |
| `optionsFirst()` | options end at the first argument, as in `env -i cmd -x` |
| `abbreviations()` | `--verb` for `--verbose` |
| `responseFiles()` | `@args.txt` |
| `multicall()` | busybox: the name of the program file picks the command |

`main(argc, argv, state)` hands a pointer to the handlers as `ctx.state`.

A handler writes its result with `ctx.print` and everything else with `ctx.note` (standard error). `cmd.capture("get x --json")`
runs a command line inside a test and returns the exit status and both outputs.

## Shell completion

Every program has a `completion` command (`--completion <shell>` when it has no commands) for Bash, Zsh, fish and
PowerShell. Commands, options, choices, files and the candidates of `complete` functions are completed.

```sh
eval "$(greet completion bash)"
```

## For AI agents and scripts

- `--schema` prints the command tree as JSON: every option with its type, choices, range, default and environment variable,
  usage, examples, exit statuses, and whether a command only reads or may destroy (`readOnly()`, `destructive()`,
  `idempotent()`). `--schema=brief` prints names and summaries; `greet hello --schema` prints one command.
- With `cmd.json()` the program takes `--json`, `ctx.json` tells the handlers, and errors become one JSON object on standard
  error: `{"error":{"code":"unknown_option","message":"...","hint":"...","candidates":["--times"],"exit":2,"retryable":false,"command":"greet hello"}}`
- The exit statuses are the same in every program: 0 ok, 1 failure, 2 wrong command line, 3 not found, 4 denied, 5 conflict,
  6 unavailable, 7 timeout, 130 cancelled.
- `ctx.confirm(question)` never waits for an answer nobody can give: without a terminal it fails and names `--yes`.

## Examples

- [`examples/grep.xl`](examples/grep.xl) is a working grep.
- [`examples/docker.xl`](examples/docker.xl) and [`examples/git.xl`](examples/git.xl) are the command surfaces of the two tools
  over made-up handlers.

## Layout

| File | Content |
|---|---|
| `src/index.xl` | what the package exports |
| `src/arg.xl` | options, arguments and their specs |
| `src/cmd.xl` | commands |
| `src/context.xl` | what a handler gets |
| `src/derive.xl` | `@cli`, options as the fields of a class |
| `src/parse.xl` | reading the command line |
| `src/value.xl` | the value types |
| `src/check.xl` | mistakes in a definition |
| `src/run.xl` | running a program, and the options the library adds |
| `src/problem.xl`, `src/report.xl`, `src/suggest.xl` | errors, exit statuses, "did you mean" |
| `src/help.xl`, `src/text.xl` | help, colors, wrapping |
| `src/schema.xl` | `--schema` |
| `src/completion.xl`, `src/complete.xl`, `src/shells.xl` | completer functions, candidates, the shell scripts |

## Limits

The width of the terminal is read from `COLUMNS`, else help is wrapped at 100 columns. Color follows `NO_COLOR`,
`FORCE_COLOR` and `TERM`.

The design takes ideas, not code, from [clap](https://docs.rs/clap), [Cobra](https://cobra.dev),
[Commander](https://github.com/tj/commander.js) and [Typer](https://typer.tiangolo.com).

## License

[Apache License 2.0](LICENSE)
