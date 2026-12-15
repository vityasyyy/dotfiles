local o = vim.opt

o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.termguicolors = true
o.winborder = "single"

o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.smartindent = true

o.ignorecase = true
o.smartcase = true
o.splitright = true
o.splitbelow = true
o.scrolloff = 4
o.updatetime = 200
o.undofile = true
o.swapfile = false
o.mouse = "a"

o.laststatus = 3
o.cmdheight = 1
o.ruler = false
o.showmode = false
o.shortmess:append("I")

-- Inline diagnostics (errors/warnings/hints)
vim.diagnostic.config({
  virtual_text = { prefix = "●", spacing = 2 },
  signs = true,
  underline = true,
  severity_sort = true,
  float = { border = "single", source = true },
})

-- Native clipboard: OSC 52 over SSH, system clipboard locally
o.clipboard = "unnamedplus"
if vim.env.SSH_CONNECTION then
  local osc52 = require("vim.ui.clipboard.osc52")
  vim.g.clipboard = {
    name = "OSC 52",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = { ["+"] = osc52.paste("+"), ["*"] = osc52.paste("*") },
  }
end

-- Minimal statusline: [MODE] filename + | git-branch (supports worktrees)
local mode_map = {
  n = "NORMAL", i = "INSERT", v = "VISUAL", V = "V-LINE",
  ["\22"] = "V-BLOCK", c = "COMMAND", t = "TERMINAL", R = "REPLACE",
}
local branch_cache = { dir = "", val = "" }

local function refresh_branch(dir)
  branch_cache.dir = dir
  branch_cache.val = ""
  if dir == "" or vim.fn.isdirectory(dir) == 0 then return end
  local out = vim.fn.system({ "git", "-C", dir, "rev-parse", "--abbrev-ref", "HEAD" })
  if vim.v.shell_error == 0 then
    branch_cache.val = vim.trim(out)
  end
end

vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained", "DirChanged" }, {
  callback = function()
    local dir = vim.fn.expand("%:p:h")
    refresh_branch(dir ~= "" and dir or vim.fn.getcwd())
  end,
})

function _G.MinimalStatusline()
  local mode = mode_map[vim.api.nvim_get_mode().mode] or vim.api.nvim_get_mode().mode:upper()
  local name = vim.fn.expand("%:t")
  if name == "" then name = "[No Name]" end
  local mod = vim.bo.modified and " +" or ""

  local dir = vim.fn.expand("%:p:h")
  if dir == "" then dir = vim.fn.getcwd() end
  if dir ~= branch_cache.dir then
    refresh_branch(dir)
  end

  local branch = branch_cache.val ~= "" and (" | " .. branch_cache.val) or ""
  return string.format("[%s] %s%s%s", mode, name, mod, branch)
end

o.statusline = "%!v:lua.MinimalStatusline()"
