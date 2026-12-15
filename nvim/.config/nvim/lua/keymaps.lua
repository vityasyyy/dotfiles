local map = vim.keymap.set

-- Buffers
map("n", "<Tab>", "<cmd>bnext<cr>", { desc = "Next Buffer" })
map("n", "<S-Tab>", "<cmd>bprev<cr>", { desc = "Previous Buffer" })
map("n", "<leader>x", "<cmd>bdelete<cr>", { desc = "Close Buffer" })
map("n", "<leader><Tab>", "<C-^>", { desc = "Alternate Buffer" })

-- Windows
map("n", "<C-h>", "<C-w>h", { desc = "Window Left" })
map("n", "<C-j>", "<C-w>j", { desc = "Window Down" })
map("n", "<C-k>", "<C-w>k", { desc = "Window Up" })
map("n", "<C-l>", "<C-w>l", { desc = "Window Right" })

-- Clear search highlight
map("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear Highlight" })

-- Save file
map({ "i", "x", "n", "s" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save File" })

-- Keep visual selection when indenting
map("v", "<", "<gv")
map("v", ">", ">gv")

-- Diagnostics & inlay hints
local diag_goto = function(count, severity)
  return function()
    vim.diagnostic.jump({ count = count, severity = severity and vim.diagnostic.severity[severity] or nil, float = true })
  end
end
map("n", "]d", diag_goto(1), { desc = "Next Diagnostic" })
map("n", "[d", diag_goto(-1), { desc = "Prev Diagnostic" })
map("n", "]e", diag_goto(1, "ERROR"), { desc = "Next Error" })
map("n", "[e", diag_goto(-1, "ERROR"), { desc = "Prev Error" })
map("n", "]w", diag_goto(1, "WARN"), { desc = "Next Warning" })
map("n", "[w", diag_goto(-1, "WARN"), { desc = "Prev Warning" })
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line Diagnostics" })
map("n", "<leader>uh", function()
  vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
end, { desc = "Toggle Inlay Hints" })

-- LSP buffer-local keymaps
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if client and client.name == "vtsls" then
      client.commands["setContext"] = function() end
    end
    local bmap = function(lhs, rhs, desc)
      map("n", lhs, rhs, { buffer = ev.buf, desc = desc })
    end
    bmap("gd", vim.lsp.buf.definition, "Goto Definition")
    bmap("gD", vim.lsp.buf.declaration, "Goto Declaration")
    bmap("gr", vim.lsp.buf.references, "References")
    bmap("gI", vim.lsp.buf.implementation, "Goto Implementation")
    bmap("gy", vim.lsp.buf.type_definition, "Goto Type Definition")
    bmap("K", vim.lsp.buf.hover, "Hover")
    bmap("<leader>cr", vim.lsp.buf.rename, "Rename")
    bmap("<leader>ca", vim.lsp.buf.code_action, "Code Action")
  end,
})
