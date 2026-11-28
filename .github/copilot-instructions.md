# Neovim Agent Wrapper

This repository is a small Neovim plugin. It opens the Copilot CLI or Claude
Code CLI in a centered, rounded floating terminal and optionally copies the
current visual selection to the `+` clipboard register first.

## Project shape

- `plugin/copilot-cli.lua` is the complete plugin implementation. Neovim
  auto-sources files under `plugin/`, so there is no setup module or runtime
  registration step.
- User commands and key mappings are both defined in the same file.
- `README.md` is the user-facing source of truth for installation, commands,
  mappings, and requirements.
- The plugin requires Neovim with `+clipboard`, and it invokes `copilot` or
  `claude` from `PATH`.

## Commands and validation

There is no package manifest, build step, test suite, or configured linter.
After editing `plugin/copilot-cli.lua`, perform this headless Neovim smoke test
from the repository root:

```sh
nvim --headless -u NONE \
  -c 'luafile plugin/copilot-cli.lua' \
  -c 'lua assert(vim.api.nvim_get_commands({})["CopilotExplain"] ~= nil)' \
  -c 'lua assert(vim.api.nvim_get_commands({})["ClaudeSuggest"] ~= nil)' \
  -c 'qa'
```

There is no separate command for running a single test because no test runner
is configured. Manual behavior checks should cover normal mode, visual mode,
clipboard availability, and each CLI executable.

## Architecture

The implementation is split into three local responsibilities:

1. `run_agent_interactive(command)` creates a scratch buffer and 80%-sized
   floating window, starts `command` with `vim.fn.termopen({ command })`, and
   enters terminal insert mode.
2. `get_visual_selection()` normalizes the `'<`/`'>` marks, including reversed
   selections, reads the selected buffer lines, and trims characterwise for
   visual mode.
3. `run_agent_command(command, opts)` dispatches user commands. When `opts.range`
   is greater than zero, it copies the selection to the `+` register before
   opening the terminal.

All user-facing commands call `run_agent_command` with either `copilot` or
`claude`. Keep command dispatch and window/selection behavior shared rather than
adding separate Copilot or Claude implementations.

## Key conventions

- Preserve the existing command/key pairing:
  - `CopilotExplain` / `<leader>ce` use visual mode and copy the selection.
  - `CopilotSuggest` / `<leader>cs` support normal and visual mode.
  - `ClaudeExplain` / `<leader>ae` use visual mode and copy the selection.
  - `ClaudeSuggest` / `<leader>as` support normal and visual mode.
- User commands use `range = true`; visual mapping behavior depends on
  `opts.range`, not on a hard-coded selection.
- Clipboard operations use Neovim's `+` register (`vim.fn.setreg("+", code)`),
  not an external clipboard process.
- Terminal launch behavior is interactive: enter insert mode immediately after
  `termopen`, and let the user's terminal exit close the session.
- Window geometry is calculated relative to the current editor dimensions on
  each invocation rather than stored as static dimensions.
- The code is plain Lua, uses two-space indentation, local helper functions,
  and no third-party runtime dependencies.
