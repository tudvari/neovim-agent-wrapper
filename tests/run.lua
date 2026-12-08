local source_win

local function test(name, callback)
  callback()
  print("ok - " .. name)
end

local function set_selection(start_row, start_col, end_row, end_col, mode)
  vim.api.nvim_set_current_win(source_win)
  vim.cmd("normal! " .. mode .. "\27")
  vim.fn.setpos("'<", { 0, start_row, start_col, 0 })
  vim.fn.setpos("'>", { 0, end_row, end_col, 0 })
end

local function run()
  assert(vim.fn.has("nvim-0.10") == 1, "Neovim 0.10 or later is required")
  vim.opt.runtimepath:prepend(".")

  local wrapper = require("agent_wrapper")
  local copied = {}
  local launched = {}
  local launch_options = {}
  local notifications = {}
  local executable = vim.fn.executable
  local setreg = vim.fn.setreg
  local termopen = vim.fn.termopen
  local jobwait = vim.fn.jobwait
  local notify = vim.notify

  vim.notify = function(message, level)
    notifications[#notifications + 1] = { message = message, level = level }
  end
  vim.fn.executable = function()
    return 1
  end
  vim.fn.setreg = function(register, value)
    copied[#copied + 1] = { register = register, value = value }
  end
  local fake_termopen = function(command, options)
    launched[#launched + 1] = command[1]
    launch_options[#launch_options + 1] = options
    return 1000 + #launched
  end
  vim.fn.termopen = fake_termopen
  vim.fn.jobwait = function()
    return { 0 }
  end

  wrapper.setup({ agent = "claude" })
  vim.cmd("runtime plugin/agent_wrapper.lua")
  test("registers AgentWrapper", function()
    assert(vim.api.nvim_get_commands({}).AgentWrapper ~= nil)
  end)

  local buf = vim.api.nvim_get_current_buf()
  source_win = vim.api.nvim_get_current_win()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "abcdef",
    "ghijkl",
    "mnopqr",
  })

  test("preserves init.lua configuration during automatic loading", function()
    vim.cmd("AgentWrapper")
    assert(launched[#launched] == "claude")
  end)
  test("leaves Alt+Up and Alt+Down available to the agent", function()
    local agent_buf = vim.api.nvim_get_current_buf()
    local terminal_maps = vim.api.nvim_buf_get_keymap(agent_buf, "t")
    local normal_maps = vim.api.nvim_buf_get_keymap(agent_buf, "n")
    local function has_mapping(maps, lhs)
      for _, mapping in ipairs(maps) do
        if mapping.lhs == lhs then
          return true
        end
      end
      return false
    end
    assert(not has_mapping(terminal_maps, "<M-Up>"))
    assert(not has_mapping(terminal_maps, "<M-Down>"))
    assert(not has_mapping(normal_maps, "<M-Up>"))
    assert(not has_mapping(normal_maps, "<M-Down>"))
  end)
  test("maps Alt+U and Alt+D to scroll the agent window", function()
    local agent_buf = vim.api.nvim_get_current_buf()
    local terminal_maps = vim.api.nvim_buf_get_keymap(agent_buf, "t")
    local normal_maps = vim.api.nvim_buf_get_keymap(agent_buf, "n")
    local function has_mapping(maps, lhs)
      for _, mapping in ipairs(maps) do
        if mapping.lhs == lhs then
          return true
        end
      end
      return false
    end
    assert(has_mapping(terminal_maps, "<M-u>"))
    assert(has_mapping(terminal_maps, "<M-d>"))
    assert(has_mapping(normal_maps, "<M-u>"))
    assert(has_mapping(normal_maps, "<M-d>"))
  end)
  launched = {}
  wrapper.setup({ agent = "copilot" })

  test("copies a characterwise selection", function()
    set_selection(1, 2, 2, 4, "v")
    vim.cmd("1,2AgentWrapper")
    assert(copied[#copied].register == "+")
    assert(copied[#copied].value == "bcdef\nghij")
  end)

  test("copies only a blockwise selection", function()
    set_selection(1, 2, 2, 4, "\22")
    vim.cmd("1,2AgentWrapper")
    assert(copied[#copied].value == "bcd\nhij")
  end)

  test("copies a reversed blockwise selection", function()
    set_selection(2, 4, 1, 2, "\22")
    vim.cmd("1,2AgentWrapper")
    assert(copied[#copied].value == "bcd\nhij")
  end)

  test("copies a linewise selection", function()
    set_selection(1, 1, 2, 1, "V")
    vim.cmd("1,2AgentWrapper")
    assert(copied[#copied].value == "abcdef\nghijkl")
  end)

  test("does not copy when the CLI is unavailable", function()
    local copy_count = #copied
    vim.api.nvim_set_current_win(source_win)
    vim.fn.executable = function()
      return 0
    end
    vim.cmd("AgentWrapper")
    assert(#copied == copy_count)
    assert(notifications[#notifications].message:match("was not found"))
  end)

  test("reports terminal launch failures", function()
    vim.api.nvim_set_current_win(source_win)
    vim.fn.executable = function()
      return 1
    end
    vim.fn.termopen = function()
      return -1
    end
    vim.cmd("AgentWrapper")
    assert(notifications[#notifications].message:match("Failed to start"))
    vim.fn.termopen = fake_termopen
  end)

  test("launches the configured CLI", function()
    assert(#launched >= 4)
    for _, command in ipairs(launched) do
      assert(command == "copilot")
    end
  end)

  test("launches Claude when configured", function()
    wrapper.setup({ agent = "claude" })
    vim.api.nvim_set_current_win(source_win)
    vim.cmd("AgentWrapper")
    assert(launched[#launched] == "claude")
  end)

  test("shows the last agent diff in a floating window", function()
    local original_cwd = vim.fn.getcwd()
    local temp_dir = vim.fn.tempname()
    assert(vim.fn.mkdir(temp_dir, "p") == 1)
    assert(vim.system({ "git", "init", "-q" }, { cwd = temp_dir }):wait().code == 0)
    local function write_file(name, content)
      local file = assert(io.open(temp_dir .. "/" .. name, "w"))
      file:write(content)
      file:close()
    end
    write_file("existing.lua", "before\n")
    write_file("preexisting.lua", "already changed\n")
    vim.api.nvim_set_current_win(source_win)
    vim.cmd("lcd " .. vim.fn.fnameescape(temp_dir))

    wrapper.setup({ agent = "copilot" })
    vim.api.nvim_set_current_win(source_win)
    vim.cmd("AgentWrapper")
    assert(vim.fn.maparg("<leader>cdi", "n") ~= "")
    write_file("existing.lua", "after\n")
    write_file("new.lua", "added\n")
    launch_options[#launch_options].on_exit(0, 0)
    vim.api.nvim_set_current_win(source_win)
    vim.cmd("lcd " .. vim.fn.fnameescape(original_cwd))

    wrapper.show_last_diff()
    assert(vim.api.nvim_win_get_config(0).relative == "editor")
    local diff = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    assert(diff:match("existing%.lua"))
    assert(diff:match("new%.lua"))
    assert(not diff:match("preexisting%.lua"))
    assert(diff:match("%-before"))
    assert(diff:match("%+after"))
    assert(diff:match("%+added"))
    assert(not diff:match("\n [^\n]"))
    vim.fn.delete(temp_dir, "rf")
  end)

  local invalid_options = {
    { agent = "unknown" },
    { window = "invalid" },
    { split = "invalid" },
    { split_ratio = 1.5 },
    { split_ratio = 100 },
  }
  for _, opts in ipairs(invalid_options) do
    test("rejects invalid configuration", function()
      assert(not pcall(wrapper.setup, opts))
    end)
  end

  vim.fn.executable = executable
  vim.fn.setreg = setreg
  vim.fn.termopen = termopen
  vim.fn.jobwait = jobwait
  vim.notify = notify
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end

vim.cmd("qa!")
