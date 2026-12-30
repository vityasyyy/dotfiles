return {
  -- Colorscheme
  {
    "ellisonleao/gruvbox.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("gruvbox")
    end,
  },

  -- Buffer tabs
  {
    "akinsho/bufferline.nvim",
    version = "*",
    event = "VeryLazy",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    keys = {
      { "<S-h>", "<cmd>BufferLineCyclePrev<cr>", desc = "Prev Buffer" },
      { "<S-l>", "<cmd>BufferLineCycleNext<cr>", desc = "Next Buffer" },
    },
    opts = {
      options = {
        diagnostics = "nvim_lsp",
        always_show_bufferline = true,
      },
    },
  },

  -- File explorer (eager so `nvim .` and `:e .` open Oil with netrw disabled)
  {
    "stevearc/oil.nvim",
    lazy = false,
    cmd = "Oil",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {
      default_file_explorer = true,
      view_options = { show_hidden = true },
      win_options = { signcolumn = "yes:2" },
      keymaps = {
        ["l"] = "actions.select",
        ["h"] = "actions.parent",
        ["<CR>"] = "actions.select",
        ["q"] = "actions.close",
        ["-"] = "actions.parent",
        ["_"] = "actions.open_cwd",
        ["g."] = "actions.toggle_hidden",
      },
    },
    keys = { { "-", "<cmd>Oil --float<cr>", desc = "Open Oil (parent directory)" } },
  },
  {
    "refractalize/oil-git-status.nvim",
    dependencies = { "stevearc/oil.nvim" },
    ft = "oil",
    config = true,
  },

  -- Keymap hints (shows available bindings when pausing after <leader> / g / [ / ])
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "helix",
      spec = {
        { "<leader>c", group = "code" },
        { "<leader>f", group = "find/file" },
        { "<leader>g", group = "git" },
        { "<leader>gh", group = "hunks" },
        { "<leader>s", group = "search" },
        { "<leader>u", group = "toggle/ui" },
      },
    },
  },

  -- Snacks: Picker + Lazygit + GitBrowse + Indent guides
  {
    "folke/snacks.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      lazygit = { enabled = true },
      gitbrowse = { enabled = true },
      indent = { enabled = true, animate = { enabled = false } },
      picker = {
        enabled = true,
        ui_select = true,
        sources = {
          files = { hidden = true },
          grep = { hidden = true },
        },
        layout = {
          cycle = true,
          preset = function()
            return vim.o.columns >= 120 and "default" or "vertical"
          end,
        },
        win = {
          input = {
            keys = {
              ["<C-q>"] = { "qflist", mode = { "i", "n" } },
              ["<a-i>"] = { "toggle_preview", mode = { "i", "n" } },
              ["<a-w>"] = { "cycle_win", mode = { "i", "n" } },
            },
          },
        },
      },
    },
    keys = {
      -- Find / Files
      { "<leader><space>", function() Snacks.picker.files() end, desc = "Find Files" },
      { "<leader>ff", function() Snacks.picker.files() end, desc = "Find Files (cwd)" },
      { "<leader>fF", function() Snacks.picker.files({ cwd = "~" }) end, desc = "Find Files (Home)" },
      { "<leader>fa", function() Snacks.picker.files({ hidden = true, ignored = true }) end, desc = "Find All Files (incl. ignored)" },
      { "<leader>fb", function() Snacks.picker.buffers() end, desc = "Buffers" },
      { "<leader>fc", function() Snacks.picker.files({ cwd = vim.fn.stdpath("config") }) end, desc = "Config Files" },
      { "<leader>fg", function() Snacks.picker.grep() end, desc = "Live Grep" },
      { "<leader>fG", function() Snacks.picker.grep({ cwd = "~" }) end, desc = "Live Grep (Home)" },
      { "<leader>fr", function() Snacks.picker.recent() end, desc = "Recent" },
      { "<leader>fR", function() Snacks.picker.recent({ filter = { cwd = true } }) end, desc = "Recent (cwd)" },
      { "<leader>fh", function() Snacks.picker.help() end, desc = "Help Pages" },
      { "<leader>fC", function() Snacks.picker.commands() end, desc = "Find Commands" },
      { "<leader>fs", function() Snacks.picker.lsp_symbols() end, desc = "Symbols (Buffer)" },
      { "<leader>fS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "Symbols (Workspace)" },
      { "<leader>f'", function() Snacks.picker.registers() end, desc = "Registers" },
      -- Search
      { "<leader>/", function() Snacks.picker.grep() end, desc = "Grep (cwd)" },
      { "<leader>sg", function() Snacks.picker.grep() end, desc = "Grep (cwd)" },
      { "<leader>sG", function() Snacks.picker.grep({ cwd = "~" }) end, desc = "Grep (Home)" },
      { "<leader>sa", function() Snacks.picker.grep({ hidden = true, ignored = true }) end, desc = "Grep All (incl. ignored)" },
      { "<leader>sw", function() Snacks.picker.grep_word() end, desc = "Grep Word / Selection", mode = { "n", "x" } },
      { "<leader>sf", function() Snacks.picker.lines() end, desc = "Search Current File" },
      { "<leader>sb", function() Snacks.picker.buffers() end, desc = "Buffers" },
      { "<leader>sh", function() Snacks.picker.recent() end, desc = "Recent Files" },
      { "<leader>sk", function() Snacks.picker.keymaps() end, desc = "Keymaps" },
      { "<leader>sR", function() Snacks.picker.resume() end, desc = "Resume Last Search" },
      { "<leader>ss", function() Snacks.picker.lsp_symbols() end, desc = "LSP Symbols (Buffer)" },
      { "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "LSP Symbols (Workspace)" },
      { "<leader>sq", function() Snacks.picker.qflist() end, desc = "Quickfix List" },
      { "<leader>sd", function() Snacks.picker.diagnostics() end, desc = "Diagnostics (Workspace)" },
      { "<leader>sD", function() Snacks.picker.diagnostics_buffer() end, desc = "Diagnostics (Buffer)" },
      -- Git
      { "<leader>gg", function() Snacks.lazygit() end, desc = "Lazygit" },
      { "<leader>gs", function() Snacks.picker.git_status() end, desc = "Git Status" },
      { "<leader>gd", function() Snacks.picker.git_diff() end, desc = "Git Diff (Hunks)" },
      { "<leader>gb", function() Snacks.picker.git_branches() end, desc = "Git Branches" },
      { "<leader>gl", function() Snacks.picker.git_log() end, desc = "Git Log" },
      { "<leader>gL", function() Snacks.picker.git_log_line() end, desc = "Git Log (Line)" },
      { "<leader>gO", function() Snacks.gitbrowse() end, desc = "Git Browse (Open URL)" },
    },
  },

  -- Treesitter (main branch rewrite: must be eager, uses install() + vim.treesitter.start())
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      local langs = {
        "bash", "c", "cmake", "comment", "cpp", "diff", "dockerfile", "go",
        "gomod", "javascript", "json", "latex", "lua", "markdown",
        "markdown_inline", "python", "terraform", "tsx", "typescript",
        "vim", "vimdoc", "yaml",
      }
      require("nvim-treesitter").install(langs)
      vim.api.nvim_create_autocmd("FileType", {
        pattern = langs,
        callback = function(ev)
          pcall(vim.treesitter.start, ev.buf)
          vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end,
      })
    end,
  },

  -- Completion
  {
    "saghen/blink.cmp",
    version = "1.*",
    event = "InsertEnter",
    opts = {
      keymap = { preset = "default" },
      completion = {
        documentation = { auto_show = true, auto_show_delay_ms = 500 },
      },
      sources = { default = { "lsp", "path", "snippets", "buffer" } },
    },
  },

  -- LSP (Neovim 0.12 native vim.lsp.config) + Mason
  {
    "mason-org/mason.nvim",
    cmd = "Mason",
    opts = {},
  },
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "mason-org/mason.nvim",
      {
        "mason-org/mason-lspconfig.nvim",
        opts = {
          ensure_installed = {
            "clangd", "gopls", "jsonls", "lua_ls", "neocmake",
            "pyright", "ruff", "texlab", "vtsls", "yamlls",
          },
        },
      },
    },
    config = function()
      vim.lsp.config("vtsls", {
        settings = { typescript = { tsserver = { maxTsServerMemory = 16384 } } },
      })
      vim.lsp.config("lua_ls", {
        settings = { Lua = { diagnostics = { globals = { "vim", "Snacks" } } } },
      })
      vim.lsp.enable({
        "clangd", "gopls", "jsonls", "lua_ls", "neocmake",
        "pyright", "ruff", "texlab", "vtsls", "yamlls",
      })
    end,
  },

  -- Formatting
  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    cmd = "ConformInfo",
    keys = {
      { "<leader>cf", function() require("conform").format({ async = true, lsp_format = "fallback" }) end, desc = "Format" },
    },
    opts = {
      formatters_by_ft = {
        c = { "clang-format" },
        cpp = { "clang-format" },
        go = { "goimports", "gofmt" },
        javascript = { "prettier" },
        json = { "prettier" },
        lua = { "stylua" },
        python = { "ruff_format" },
        typescript = { "prettier" },
        typescriptreact = { "prettier" },
        yaml = { "prettier" },
      },
      notify_on_error = false,
      format_on_save = { timeout_ms = 1000, lsp_format = "fallback" },
    },
  },

  -- Linting
  {
    "mfussenegger/nvim-lint",
    event = { "BufReadPost", "BufWritePost" },
    config = function()
      local lint = require("lint")
      lint.linters_by_ft = { go = { "golangcilint" } }
      vim.api.nvim_create_autocmd({ "BufWritePost", "InsertLeave" }, {
        callback = function()
          if vim.bo.filetype == "go" and vim.fn.executable("golangci-lint") == 1 then
            lint.try_lint()
          end
        end,
      })
    end,
  },

  -- Git signs, hunks, and inline/floating blame
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      on_attach = function(buf)
        local gs = require("gitsigns")
        local bmap = function(mode, lhs, rhs, desc)
          vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
        end
        bmap("n", "]h", function() gs.nav_hunk("next") end, "Next Hunk")
        bmap("n", "[h", function() gs.nav_hunk("prev") end, "Prev Hunk")
        bmap({ "n", "v" }, "<leader>ghs", ":Gitsigns stage_hunk<cr>", "Stage Hunk")
        bmap({ "n", "v" }, "<leader>ghr", ":Gitsigns reset_hunk<cr>", "Reset Hunk")
        bmap("n", "<leader>ghS", gs.stage_buffer, "Stage Buffer")
        bmap("n", "<leader>ghu", gs.undo_stage_hunk, "Undo Stage Hunk")
        bmap("n", "<leader>ghp", gs.preview_hunk_inline, "Preview Hunk Inline")
        bmap("n", "<leader>ghd", gs.diffthis, "Diff This")
        bmap("n", "<leader>gB", function() gs.blame_line({ full = true }) end, "Git Blame Line")
        bmap("n", "<leader>ug", gs.toggle_current_line_blame, "Toggle Inline Git Blame")
      end,
    },
  },

  -- Auto-pairs
  {
    "echasnovski/mini.pairs",
    event = "InsertEnter",
    opts = {},
  },

  -- LaTeX (lazy-loaded on tex files)
  {
    "lervag/vimtex",
    ft = { "tex", "plaintex", "bib" },
    init = function()
      vim.g.vimtex_version_check = 0
      vim.g.vimtex_view_method = "skim"
    end,
  },

  -- Markdown preview (lazy-loaded)
  {
    "iamcco/markdown-preview.nvim",
    cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
    ft = { "markdown" },
    build = "cd app && npm install",
    init = function()
      vim.g.mkdp_filetypes = { "markdown" }
    end,
  },

  -- Multi-cursor
  {
    "mg979/vim-visual-multi",
    branch = "master",
    keys = { { "<C-n>", mode = { "n", "v" } }, { "<C-A-n>", mode = { "n", "v" } } },
    init = function()
      vim.g.VM_maps = {
        ["Find Under"] = "<C-n>",
        ["Find Subword Under"] = "<C-n>",
        ["Select All"] = "<C-A-n>",
      }
    end,
  },
}
