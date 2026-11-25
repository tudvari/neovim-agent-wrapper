local function run_copilot_interactive()
  local width = math.floor(vim.o.columns * 0.8)
  local height = math.floor(vim.o.lines * 0.8)
  local col = math.floor((vim.o.columns - width) / 2)
  local row = math.floor((vim.o.lines - height) / 2)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    col = col,
    row = row,
    style = "minimal",
    border = "rounded",
  })

  vim.fn.termopen("copilot")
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

local function run_copilot_command(opts)
  if opts.range > 0 then
    local code = get_visual_selection()
    if code and code ~= "" then
      vim.fn.setreg("+", code)
      vim.notify("Kijelölt kód vágólapra másolva!", vim.log.levels.INFO)
    end
  end

  run_copilot_interactive()
end

vim.api.nvim_create_user_command("CopilotExplain", run_copilot_command, { range = true })
vim.api.nvim_create_user_command("CopilotSuggest", run_copilot_command, { range = true })

vim.keymap.set("v", "<leader>ce", ":CopilotExplain<CR>", { desc = "Copilot CLI: Interactive Explain" })
vim.keymap.set({ "n", "v" }, "<leader>cs", ":CopilotSuggest<CR>", { desc = "Copilot CLI: Interactive Suggest" })
