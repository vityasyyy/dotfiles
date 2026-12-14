vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("options")
require("keymaps")

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  local out = vim.fn.system({
    "git", "clone", "--filter=blob:none", "--branch=stable",
    "https://github.com/folke/lazy.nvim.git", lazypath,
  })
  if vim.v.shell_error ~= 0 then
    error("Failed to clone lazy.nvim:\n" .. out)
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup(require("plugins"), {
  defaults = { lazy = true },
  install = { colorscheme = { "gruvbox", "habamax" } },
  checker = { enabled = false },
  performance = {
    rtp = {
      disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin", "netrwPlugin" },
    },
  },
})

vim.api.nvim_create_user_command("DiagnosticsDump", function()
  local lines = {}
  for _, d in ipairs(vim.diagnostic.get(nil)) do
    local file = vim.api.nvim_buf_get_name(d.bufnr)
    file = file ~= "" and file or "[No Name]"
    local msg = (d.message or ""):gsub("[\r\n]+", " ")
    lines[#lines + 1] = string.format("%s:%d:%d: %s", file, (d.lnum or 0) + 1, (d.col or 0) + 1, msg)
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  local w, h = math.floor(vim.o.columns * 0.8), math.floor(vim.o.lines * 0.8)
  vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = w,
    height = h,
    row = math.floor((vim.o.lines - h) / 2),
    col = math.floor((vim.o.columns - w) / 2),
    style = "minimal",
    border = "rounded",
  })
end, {})
