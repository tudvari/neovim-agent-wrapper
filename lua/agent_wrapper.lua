local M = {}

local defaults = {
  agent = "copilot",
  window = "float",
  split = "below",
  split_ratio = 50,
}

local config = vim.deepcopy(defaults)
local active_agent
local is_setup = false

local function find_window_for_buffer(buf)
  for _, tabpage in ipairs(vim.api.nvim_list_tabpages()) do
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
      if vim.api.nvim_win_get_buf(win) == buf then
        return win
      end
    end
  end
end

local function open_agent_window(buf)
  local window = config.window or "float"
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
      error("config.split_ratio must be an integer from 1 to 99")
    end
    local dimension = (split == "left" or split == "right")
      and vim.o.columns
      or vim.o.lines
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

  return vim.api.nvim_get_current_win()
end

local function set_agent_keymaps(buf, agent_win)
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
end

local function agent_is_running()
  return active_agent
    and active_agent.job
    and active_agent.job > 0
    and vim.fn.jobwait({ active_agent.job }, 0)[1] == -1
end

local function focus_active_agent()
  if not agent_is_running() then
    return false
  end

  if not vim.api.nvim_buf_is_valid(active_agent.buf) then
    vim.notify("An agent is already running, but its terminal buffer is unavailable.", vim.log.levels.WARN)
    return true
  end

  local agent_win = find_window_for_buffer(active_agent.buf)
  if not agent_win then
    agent_win = open_agent_window(active_agent.buf)
    set_agent_keymaps(active_agent.buf, agent_win)
  end

  active_agent.win = agent_win
  vim.api.nvim_set_current_win(agent_win)
  vim.notify("An agent is already running; focusing its terminal.", vim.log.levels.INFO)
  vim.cmd("startinsert")
  return true
end

local function run_agent_interactive(command)
  if focus_active_agent() then
    return
  end

  local previous_buf = active_agent and active_agent.buf
  local agent_win = previous_buf
    and vim.api.nvim_buf_is_valid(previous_buf)
    and find_window_for_buffer(previous_buf)
  local buf = vim.api.nvim_create_buf(false, true)

  if agent_win then
    vim.api.nvim_win_set_buf(agent_win, buf)
  else
    agent_win = open_agent_window(buf)
  end
  if previous_buf and vim.api.nvim_buf_is_valid(previous_buf) then
    vim.api.nvim_buf_delete(previous_buf, { force = true })
  end

  active_agent = { buf = buf, win = agent_win }
  set_agent_keymaps(buf, agent_win)

  active_agent.job = vim.fn.termopen({ command }, {
    on_exit = function()
      vim.schedule(function()
        if not active_agent or active_agent.buf ~= buf then
          return
        end

        for _, tabpage in ipairs(vim.api.nvim_list_tabpages()) do
          for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
            if vim.api.nvim_win_get_buf(win) == buf then
              vim.api.nvim_win_close(win, true)
            end
          end
        end

        if vim.api.nvim_buf_is_valid(buf) then
          vim.api.nvim_buf_delete(buf, { force = true })
        end
        active_agent = nil
      end)
    end,
  })
  if active_agent.job <= 0 then
    if vim.api.nvim_win_is_valid(agent_win) then
      vim.api.nvim_win_close(agent_win, true)
    end
    if vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_delete(buf, { force = true })
    end
    active_agent = nil
    vim.notify("Failed to start " .. command .. ".", vim.log.levels.ERROR)
    return
  end

  vim.cmd("startinsert")
end

local function get_visual_selection()
  local start_pos = vim.fn.getpos("'<")
  local end_pos = vim.fn.getpos("'>")
  local lines = vim.fn.getregion(start_pos, end_pos, {
    type = vim.fn.visualmode(),
    exclusive = vim.o.selection == "exclusive",
  })
  return table.concat(lines, "\n")
end

local function run_agent_command(command, opts)
  if vim.fn.executable(command) ~= 1 then
    vim.notify(command .. " was not found on PATH.", vim.log.levels.ERROR)
    return
  end

  if opts.range and opts.range > 0 then
    local code = get_visual_selection()
    if code and code ~= "" then
      vim.fn.setreg("+", code)
      vim.notify("Selected code copied to clipboard.", vim.log.levels.INFO)
    end
  end

  run_agent_interactive(command)
end

function M.setup(opts)
  if opts ~= nil and type(opts) ~= "table" then
    error("agent_wrapper.setup expects a table")
  end
  if opts == nil and is_setup then
    return
  end

  local new_config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})

  if new_config.agent ~= "copilot" and new_config.agent ~= "claude" then
    error('agent_wrapper.setup: agent must be "copilot" or "claude"')
  end
  if new_config.window ~= "float" and new_config.window ~= "split" then
    error('agent_wrapper.setup: window must be "float" or "split"')
  end
  if new_config.split ~= "below"
    and new_config.split ~= "above"
    and new_config.split ~= "left"
    and new_config.split ~= "right"
  then
    error('agent_wrapper.setup: split must be "below", "above", "left", or "right"')
  end
  if type(new_config.split_ratio) ~= "number"
    or new_config.split_ratio % 1 ~= 0
    or new_config.split_ratio < 1
    or new_config.split_ratio > 99
  then
    error("agent_wrapper.setup: split_ratio must be an integer from 1 to 99")
  end

  config = new_config
  is_setup = true

  vim.api.nvim_create_user_command("AgentWrapper", function(command_opts)
    run_agent_command(config.agent, command_opts)
  end, { range = true, force = true })

  vim.keymap.set("v", "<leader>ce", ":AgentWrapper<CR>", {
    desc = "Agent wrapper: explain selection with configured agent",
  })
  vim.keymap.set({ "n", "v" }, "<leader>cs", ":AgentWrapper<CR>", {
    desc = "Agent wrapper: run configured agent",
  })
end

return M
