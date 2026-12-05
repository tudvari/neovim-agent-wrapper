# Project Skills

This guide describes the repository-specific knowledge and checks needed to
make safe changes to Neovim Agent Wrapper.

## Project Overview

Neovim Agent Wrapper is a small Lua plugin that opens either GitHub Copilot CLI
or Claude Code CLI in a floating window or split terminal. A visual selection
is copied to Neovim's `+` register before the CLI starts.

Requirements:

- Neovim 0.10 or later.
- The selected executable, `copilot` or `claude`, on `PATH`.
- A working `+clipboard` provider when copying a visual selection.

## Repository Layout

- `plugin/agent_wrapper.lua` is Neovim's automatically sourced runtime entry
  point. It loads the module and applies default setup once.
- `lua/agent_wrapper.lua` contains configuration, user commands, mappings,
  selection handling, terminal lifecycle, and window management.
- `tests/run.lua` is the dependency-free headless regression suite.
- `.github/workflows/test.yml` runs the headless tests in CI.
- `README.md` is the user-facing source of truth for installation, options,
  mappings, requirements, and examples.

There is no package manager manifest, build step, external Lua dependency, or
separate test framework.

## Runtime Behavior

- The defaults are `agent = "copilot"`, `window = "float"`, `split = "below"`,
  and `split_ratio = 50`.
- `require("agent_wrapper").setup(opts)` validates options and defines the
  `:AgentWrapper` command and key mappings.
- Calling `setup(opts)` with options before the runtime entry point is loaded
  must preserve those options when the entry point subsequently calls
  `setup()` with no arguments. A later explicit `setup(opts)` may reconfigure
  the plugin.
- `:AgentWrapper` and `<leader>cs` run the configured CLI. In visual mode,
  ranged invocation copies the selection first. `<leader>ce` is a visual-mode
  mapping that also copies the selection.
- Characterwise, linewise, and blockwise visual selections are extracted using
  Neovim's region API. Respect reversed selections and the `selection` option;
  do not replace this with line-only copying or an external clipboard process.
- Use `vim.fn.termopen({ command })` to launch the executable without shell
  interpolation. Report unavailable executables and failed launches clearly.
- Keep Copilot and Claude dispatch on the shared command/terminal path; avoid
  separate implementations for each CLI.
- Support only one active agent terminal at a time. Preserve its focus/reuse
  behavior and clean up its buffer/window when the process exits.
- Calculate float and split geometry from the current editor dimensions when
  opening a terminal.

## Configuration and Documentation

Supported options:

| Option | Default | Allowed values |
| --- | --- | --- |
| `agent` | `"copilot"` | `"copilot"`, `"claude"` |
| `window` | `"float"` | `"float"`, `"split"` |
| `split` | `"below"` | `"below"`, `"above"`, `"left"`, `"right"` |
| `split_ratio` | `50` | Integer from `1` to `99` |

When changing configuration behavior, keep the setup implementation, README
table, and all code examples consistent. Examples should state `agent`
explicitly, including examples that use Copilot. The lazy.nvim specification
uses `main = "agent_wrapper"` and its `opts` are passed to `setup()`.

## Code Conventions

- Use plain Lua, two-space indentation, and local helpers.
- Prefer Neovim APIs and existing shared helpers over shell commands or
  duplicated agent-specific logic.
- Keep changes focused. Do not add runtime dependencies or a build system for
  changes that can be handled with the existing Lua module.
- Surface invalid configuration and runtime errors to the user; do not silently
  fall back to another agent or window mode.

## Validation

Run the headless regression suite from the repository root:

```sh
nvim --headless -u NONE -c 'set rtp^=.' -c 'luafile tests/run.lua'
```

For changes to plugin startup or command registration, also smoke-test automatic
runtime loading:

```sh
nvim --headless -u NONE \
  -c 'set rtp^=.' \
  -c 'runtime plugin/agent_wrapper.lua' \
  -c 'lua assert(vim.api.nvim_get_commands({}).AgentWrapper ~= nil)' \
  -c 'qa!'
```

Run `git diff --check` before handing off changes. Documentation-only changes do
not require the Neovim test suite unless examples or documented behavior changed
in a way that needs verification.
