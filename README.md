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
}
```

Currently, the plugin must be installed via SSH.

The plugin loads automatically and defines these mappings:

| Mapping | Action |
| --- | --- |
| `<leader>ce` in visual mode | Copy the selection and open Copilot CLI |
| `<leader>cs` in normal or visual mode | Open Copilot CLI; copy the selection in visual mode |
| `<leader>ae` in visual mode | Copy the selection and open Claude Code CLI |
| `<leader>as` in normal or visual mode | Open Claude Code CLI; copy the selection in visual mode |

You can also run `:CopilotExplain`, `:CopilotSuggest`, `:ClaudeExplain`, or
`:ClaudeSuggest`. Run a command after selecting text to copy that selection
before the CLI opens.

## Configuration

Edit the `config` table at the top of `plugin/agent_wrapper.lua` to configure
the plugin. The CLI opens in a centered floating terminal by default.

| Option | Default | Values | Description |
| --- | --- | --- | --- |
| `window` | `"float"` | `"float"`, `"split"` | Display the CLI in a floating window or a regular split. |
| `split` | `"below"` | `"below"`, `"above"`, `"left"`, `"right"` | Position of the CLI split; only used when `window = "split"`. |
| `split_ratio` | `50` | Number from `1` to `99` | Percentage of the split given to the CLI; only used when `window = "split"`. |

For example, to open the CLI below the editor and give it 30% of the available
height (leaving approximately 70% for the editor), set the table to:

```lua
local config = {
  window = "split",
  split = "below",
  split_ratio = 30,
}
```

For a vertical split on the right, configure:

```lua
local config = {
  window = "split",
  split = "right",
  split_ratio = 30,
}
```

`split_ratio` controls the CLI terminal's share, with the editor using the
remaining space. Close the terminal using its normal exit command (for example,
`Ctrl-d`).
