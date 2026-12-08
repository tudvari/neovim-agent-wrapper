# Neovim Agent Wrapper

A small Neovim plugin for opening the GitHub Copilot CLI or Claude Code CLI in a
floating or split terminal. When invoked with a visual selection, it copies the
selected code to the system clipboard before opening the CLI.

## Requirements

- Neovim 0.10 or later
- The configured CLI (`copilot` or `claude`) installed and available on `PATH`
- Git for the last-run diff preview
- A working Neovim `+clipboard` provider to copy visual selections; normal-mode
  invocations do not require clipboard access

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "tudvari/neovim-agent-wrapper",
  main = "agent_wrapper",
  opts = {
    agent = "copilot",
    window = "split",
    split = "right",
    split_ratio = 30,
  },
}
```

The plugin defines these mappings during setup. Both run the configured agent;
the visual mappings also copy the selection first:

| Mapping | Action |
| --- | --- |
| `<leader>ce` in visual mode | Run the configured agent with the selection copied |
| `<leader>cs` in normal or visual mode | Run the configured agent; copy the selection in visual mode |
| `<leader>cdi` in normal mode | Show the last completed agent run's changes in a floating diff window |

You can also run `:AgentWrapper`. Run it after selecting text to copy that
selection before the CLI opens.

The diff preview groups changes by file and shows only added/removed lines.
It compares the repository state before and after the last agent run, so
pre-existing changes are excluded. Press `q` or `<Esc>` to close it. The agent
still runs outside a Git repository, but its diff preview is unavailable there.

Only one agent terminal runs at a time. Invoking the mapping or command while an
agent is running focuses the existing terminal instead. After it exits, the
next invocation reuses its window for the new session when possible.

While the CLI is active, press `<C-w>` (Ctrl+w) or `<M-w>` (Alt+w) to focus
another editor window without closing the agent terminal. The agent terminal
stays open in its original window. Arrow keys are passed through to the CLI,
so interactive prompts and choice lists can use them normally.

Scroll the CLI output using its built-in controls:

- **Copilot CLI:** Use the mouse wheel or `PageUp`/`PageDown`. Scrolling up
  pauses auto-scroll; scroll to the bottom or use **Jump to latest** to resume.
- **Claude Code CLI:** Run `/tui fullscreen` to enable fullscreen rendering.
  Use the mouse wheel or `PageUp`/`PageDown` to scroll, `Ctrl+Home` to jump to
  the start, and `Ctrl+End` to return to the latest message. On a MacBook,
  `Fn+Up`/`Fn+Down` send `PageUp`/`PageDown`. Press `Ctrl+O` for transcript
  mode, where `j`/`k`, `g`/`G`, and `Ctrl+B`/`Ctrl+F` navigate the conversation.

## Configuration

The plugin is configured with `require("agent_wrapper").setup(opts)`. It loads
with the defaults when installed without a plugin manager configuration. You
can call `setup()` directly from your `init.lua`; the plugin's automatic load
will preserve options already set this way.

| Option | Default | Values | Description |
| --- | --- | --- | --- |
| `agent` | `"copilot"` | `"copilot"`, `"claude"` | CLI to run. |
| `window` | `"float"` | `"float"`, `"split"` | Display the CLI in a floating window or a regular split. |
| `split` | `"below"` | `"below"`, `"above"`, `"left"`, `"right"` | Position of the CLI split; only used when `window = "split"`. |
| `split_ratio` | `50` | Integer from `1` to `99` | Percentage of the split given to the CLI; only used when `window = "split"`. |

For example, to use Claude Code and open it below the editor with 30% of the
available height (leaving approximately 70% for the editor), use:

```lua
require("agent_wrapper").setup({
  agent = "claude",
  window = "split",
  split = "below",
  split_ratio = 30,
})
```

Set `agent = "copilot"` to use GitHub Copilot CLI instead. For a vertical split
on the right, set:

```lua
require("agent_wrapper").setup({
  agent = "copilot",
  window = "split",
  split = "right",
  split_ratio = 30,
})
```

`split_ratio` controls the CLI terminal's share, with the editor using the
remaining space. Close the terminal using its normal exit command (for example,
`Ctrl-d`).

## Tests

Run the headless test suite from the repository root:

```sh
nvim --headless -u NONE -c 'set rtp^=.' -c 'luafile tests/run.lua'
```
