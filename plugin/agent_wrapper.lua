if vim.g.loaded_agent_wrapper then
  return
end

vim.g.loaded_agent_wrapper = true
require("agent_wrapper").setup()
