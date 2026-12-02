local M = {}

local defaults = {
  window = "float",
  split = "below",
  split_ratio = 50,
}

local config = vim.deepcopy(defaults)

local function run_agent_interactive(command)
  local window = config.window or "float"
  local buf = vim.api.nvim_create_buf(false, true)
  if window == "float" then
    local width = math.floor(vim.o.columns * 0.8)
    local height = math.floor(vim.o.lines * 0.8)
    local col = math.floor((vim.o.columns - width) / 2)
    local row = math.floor((vim.o.lines - height) / 2)

    vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      width = width,
      height = height,
      col = col,
      row = row,
      style = "minimal",
      border = "rounded",
    })
  elseif window == "split" then
    local split = config.split or "below"
    local commands = {
      below = "botright split",
      above = "topleft split",
      left = "topleft vsplit",
      right = "botright vsplit",
    }
    local split_command = commands[split]
    if not split_command then
      error("config.split must be below, above, left, or right")
    end

    local split_ratio = config.split_ratio or 50
    if type(split_ratio) ~= "number" or split_ratio < 1 or split_ratio > 99 then
      error("config.split_ratio must be a number from 1 to 99")
    end
    local dimension = (split == "left" or split == "right")
      and vim.api.nvim_win_get_width(0)
      or vim.api.nvim_win_get_height(0)
    local split_size = math.max(1, math.floor(dimension * split_ratio / 100))

    vim.cmd(split_command)
    vim.api.nvim_win_set_buf(0, buf)
    if split == "left" or split == "right" then
      vim.api.nvim_win_set_width(0, split_size)
    else
      vim.api.nvim_win_set_height(0, split_size)
    end
  else
    error("config.window must be float or split")
  end

  local agent_win = vim.api.nvim_get_current_win()
  local function focus_editor_window()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if win ~= agent_win
        and vim.api.nvim_win_is_valid(win)
        and vim.api.nvim_win_get_config(win).relative == ""
      then
        vim.cmd("stopinsert")
        vim.api.nvim_set_current_win(win)
        return
      end
    end

    vim.notify("No other editor window to switch to", vim.log.levels.WARN)
  end
  vim.keymap.set("t", "<C-w>", focus_editor_window, {
    buffer = buf,
    desc = "Agent wrapper: focus another window",
  })
  vim.keymap.set("t", "<M-w>", focus_editor_window, {
    buffer = buf,
    desc = "Agent wrapper: focus another window",
  })

  vim.fn.termopen({ command })
  vim.cmd("startinsert")
end

local function get_visual_selection()
  local start_pos = vim.fn.getpos("'<")
  local end_pos = vim.fn.getpos("'>")
  local srow, scol = start_pos[2], start_pos[3]
  local erow, ecol = end_pos[2], end_pos[3]

  if srow > erow or (srow == erow and scol > ecol) then
    srow, erow = erow, srow
    scol, ecol = ecol, scol
  end

  local lines = vim.api.nvim_buf_get_lines(0, srow - 1, erow, false)
  if #lines == 0 then return nil end

  if vim.fn.visualmode() == "v" then
    if #lines == 1 then
      lines[1] = string.sub(lines[1], scol, ecol)
    else
      lines[1] = string.sub(lines[1], scol)
      lines[#lines] = string.sub(lines[#lines], 1, ecol)
    end
  end

  return table.concat(lines, "\n")
end

local function run_agent_command(command, opts)
  if opts.range > 0 then
    local code = get_visual_selection()
    if code and code ~= "" then
      vim.fn.setreg("+", code)
      vim.notify("Kijelölt kód vágólapra másolva!", vim.log.levels.INFO)
    end
  end

  run_agent_interactive(command)
end

function M.setup(opts)
  if opts ~= nil and type(opts) ~= "table" then
    error("agent_wrapper.setup expects a table")
  end

  config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})

  vim.api.nvim_create_user_command("CopilotExplain", function(command_opts)
    run_agent_command("copilot", command_opts)
  end, { range = true, force = true })
  vim.api.nvim_create_user_command("CopilotSuggest", function(command_opts)
    run_agent_command("copilot", command_opts)
  end, { range = true, force = true })
  vim.api.nvim_create_user_command("ClaudeExplain", function(command_opts)
    run_agent_command("claude", command_opts)
  end, { range = true, force = true })
  vim.api.nvim_create_user_command("ClaudeSuggest", function(command_opts)
    run_agent_command("claude", command_opts)
  end, { range = true, force = true })

  vim.keymap.set("v", "<leader>ce", ":CopilotExplain<CR>", { desc = "Copilot CLI: Interactive Explain" })
  vim.keymap.set({ "n", "v" }, "<leader>cs", ":CopilotSuggest<CR>", { desc = "Copilot CLI: Interactive Suggest" })
  vim.keymap.set("v", "<leader>ae", ":ClaudeExplain<CR>", { desc = "Claude CLI: Interactive Explain" })
  vim.keymap.set({ "n", "v" }, "<leader>as", ":ClaudeSuggest<CR>", { desc = "Claude CLI: Interactive Suggest" })
end

return M
