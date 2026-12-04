# Neovim Agent Wrapper

A small Neovim plugin for opening the GitHub Copilot CLI or Claude Code CLI in a
floating or split terminal. When invoked with a visual selection, it copies the
selected code to the system clipboard before opening the CLI.

## Requirements

- Neovim
- The `copilot` CLI and/or `claude` CLI installed and available on `PATH`
- A working Neovim `+clipboard` provider to copy selections

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "git@github.com:tudvari/neovim-agent-wrapper.git",
  main = "agent_wrapper",
  opts = {
    window = "split",
    split = "right",
    split_ratio = 30,
  },
}
```

Currently, the plugin must be installed via SSH.

The plugin defines these mappings during setup:

| Mapping | Action |
| --- | --- |
| `<leader>ce` in visual mode | Copy the selection and open Copilot CLI |
| `<leader>cs` in normal or visual mode | Open Copilot CLI; copy the selection in visual mode |
| `<leader>ae` in visual mode | Copy the selection and open Claude Code CLI |
| `<leader>as` in normal or visual mode | Open Claude Code CLI; copy the selection in visual mode |

You can also run `:CopilotExplain`, `:CopilotSuggest`, `:ClaudeExplain`, or
`:ClaudeSuggest`. Run a command after selecting text to copy that selection
before the CLI opens.

Only one agent terminal runs at a time. Invoking another command while an agent
is running focuses the existing terminal instead. After it exits, the next
invocation reuses its window for the new session when possible.

While the CLI is active, press `<C-w>` (Ctrl+w) or `<M-w>` (Alt+w) to focus
another editor window without closing the agent terminal. The agent terminal
stays open in its original window.

## Configuration

The plugin is configured with `require("agent_wrapper").setup(opts)`. It loads
with the defaults when installed without a plugin manager configuration.

| Option | Default | Values | Description |
| --- | --- | --- | --- |
| `window` | `"float"` | `"float"`, `"split"` | Display the CLI in a floating window or a regular split. |
| `split` | `"below"` | `"below"`, `"above"`, `"left"`, `"right"` | Position of the CLI split; only used when `window = "split"`. |
| `split_ratio` | `50` | Number from `1` to `99` | Percentage of the split given to the CLI; only used when `window = "split"`. |

For example, to open the CLI below the editor and give it 30% of the available
height (leaving approximately 70% for the editor), use:

```lua
require("agent_wrapper").setup({
  window = "split",
  split = "below",
  split_ratio = 30,
})
```

For a vertical split on the right, set:

```lua
require("agent_wrapper").setup({
  window = "split",
  split = "right",
  split_ratio = 30,
})
```

`split_ratio` controls the CLI terminal's share, with the editor using the
remaining space. Close the terminal using its normal exit command (for example,
`Ctrl-d`).
