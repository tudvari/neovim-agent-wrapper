# Neovim Agent Wrapper

A small Neovim plugin for opening the GitHub Copilot CLI or Claude Code CLI in a
floating terminal. When invoked with a visual selection, it copies the selected
code to the system clipboard before opening the CLI.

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

The CLI opens in a centered floating terminal window. Close it using the
terminal's normal exit command (for example, `Ctrl-d`).
