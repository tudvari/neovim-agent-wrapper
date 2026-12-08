local M = {}

local defaults = {
  agent = "copilot",
  window = "float",
  split = "below",
  split_ratio = 50,
}

local config = vim.deepcopy(defaults)
local active_agent
local last_agent_diff
local last_diff_error
local is_setup = false

local function run_git(args, cwd, index_path)
  if vim.fn.executable("git") ~= 1 then
    return nil, "git was not found on PATH"
  end

  local command = { "git" }
  vim.list_extend(command, args)
  local options = { cwd = cwd, text = true }
  if index_path then
    options.env = { GIT_INDEX_FILE = index_path }
  end

  local result = vim.system(command, options):wait()
  if result.code ~= 0 then
    return nil, vim.trim(result.stderr ~= "" and result.stderr or result.stdout)
  end
  return vim.trim(result.stdout)
end

local function capture_worktree_tree(cwd)
  local root, err = run_git({ "rev-parse", "--show-toplevel" }, cwd)
  if not root then
    return nil, nil, err
  end

  local index_path = vim.fn.tempname()
  local head = run_git({ "rev-parse", "--verify", "HEAD" }, root)
  local read_tree_args = head and { "read-tree", head } or { "read-tree", "--empty" }
  local _, read_tree_error = run_git(read_tree_args, root, index_path)
  if read_tree_error then
    vim.fn.delete(index_path)
    return nil, nil, read_tree_error
  end

  local _, add_error = run_git({ "add", "-A", "--" }, root, index_path)
  if add_error then
    vim.fn.delete(index_path)
    return nil, nil, add_error
  end

  local tree, tree_error = run_git({ "write-tree" }, root, index_path)
  vim.fn.delete(index_path)
  if not tree then
    return nil, nil, tree_error
  end

  return tree, root
end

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

local function open_diff_window(diff)
  local lines = diff ~= "" and vim.split(diff, "\n", { trimempty = true })
    or { "No changes from the last agent session." }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "diff"
  vim.bo[buf].modifiable = false

  local width = math.max(1, math.floor(vim.o.columns * 0.8))
  local height = math.max(1, math.floor(vim.o.lines * 0.8))
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.floor((vim.o.lines - height) / 2),
    style = "minimal",
    border = "rounded",
    title = " Agent diff ",
    title_pos = "center",
  })

  local close = function()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  vim.keymap.set("n", "q", close, { buffer = buf, desc = "Close agent diff" })
  vim.keymap.set("n", "<Esc>", close, { buffer = buf, desc = "Close agent diff" })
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
  vim.keymap.set("t", "<Up>", "<C-\\><C-n><C-y>", {
    buffer = buf,
    desc = "Agent wrapper: scroll terminal up",
  })
  vim.keymap.set("t", "<Down>", "<C-\\><C-n><C-e>", {
    buffer = buf,
    desc = "Agent wrapper: scroll terminal down",
  })
  vim.keymap.set("n", "<Up>", "<C-y>", {
    buffer = buf,
    desc = "Agent wrapper: scroll terminal up",
  })
  vim.keymap.set("n", "<Down>", "<C-e>", {
    buffer = buf,
    desc = "Agent wrapper: scroll terminal down",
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

  local baseline_tree, repo_root, diff_error = capture_worktree_tree(vim.fn.getcwd())
  last_agent_diff = nil
  last_diff_error = diff_error
  if diff_error then
    vim.notify("Could not capture agent diff: " .. diff_error, vim.log.levels.WARN)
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

  active_agent = {
    buf = buf,
    win = agent_win,
    baseline_tree = baseline_tree,
    repo_root = repo_root,
  }
  set_agent_keymaps(buf, agent_win)

  active_agent.job = vim.fn.termopen({ command }, {
    on_exit = function()
      local function finish()
        if not active_agent or active_agent.buf ~= buf then
          return
        end

        if active_agent.baseline_tree and active_agent.repo_root then
          local current_tree, _, snapshot_error = capture_worktree_tree(active_agent.repo_root)
          if not current_tree then
            last_diff_error = snapshot_error
          else
            local diff, diff_command_error = run_git({
              "diff",
              "--no-ext-diff",
              "--no-color",
              "--unified=0",
              active_agent.baseline_tree,
              current_tree,
            }, active_agent.repo_root)
            last_agent_diff = diff
            last_diff_error = diff_command_error
          end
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
      end

      if vim.in_fast_event() then
        vim.schedule(finish)
      else
        finish()
      end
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

function M.show_last_diff()
  if last_diff_error then
    vim.notify("Agent diff is unavailable: " .. last_diff_error, vim.log.levels.ERROR)
    return
  end
  if last_agent_diff == nil then
    vim.notify("No completed agent diff is available.", vim.log.levels.WARN)
    return
  end
  open_diff_window(last_agent_diff)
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
  vim.keymap.set("n", "<leader>cdi", M.show_last_diff, {
    desc = "Agent wrapper: show the last agent diff",
  })
end

return M
