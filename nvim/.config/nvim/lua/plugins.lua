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

  -- Picker (Snacks)
  {
    "folke/snacks.nvim",
    lazy = false,
    opts = {
      picker = {
        enabled = true,
        ui_select = true,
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
      { "<leader><space>", function() Snacks.picker.files() end, desc = "Find Files" },
      { "<leader>fF", function() Snacks.picker.files({ cwd = "~" }) end, desc = "Find Files (Home)" },
      { "<leader>fg", function() Snacks.picker.grep() end, desc = "Live Grep" },
      { "<leader>fG", function() Snacks.picker.grep({ cwd = "~" }) end, desc = "Live Grep (Home)" },
      { "<leader>sf", function() Snacks.picker.lines() end, desc = "Grep Current File" },
      { "<leader>sg", function() Snacks.picker.grep() end, desc = "Grep (Root Dir)" },
      { "<leader>sG", function() Snacks.picker.grep({ cwd = "~" }) end, desc = "Grep (Home)" },
      { "<leader>sb", function() Snacks.picker.buffers() end, desc = "Buffers" },
      { "<leader>sh", function() Snacks.picker.recent() end, desc = "Recent Files" },
      { "<leader>sq", function() Snacks.picker.qflist() end, desc = "Quickfix List" },
      { "<leader>fh", function() Snacks.picker.help() end, desc = "Help Pages" },
      { "<leader>fC", function() Snacks.picker.commands() end, desc = "Find Commands" },
      { "<leader>fs", function() Snacks.picker.lsp_symbols() end, desc = "Symbols (Buffer)" },
      { "<leader>fS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "Symbols (Workspace)" },
      { "<leader>fc", function() Snacks.picker.files({ cwd = vim.fn.stdpath("config") }) end, desc = "Config Files" },
      { "<leader>f'", function() Snacks.picker.registers() end, desc = "Registers" },
      { "<leader>fr", function() Snacks.picker.recent() end, desc = "Recent" },
      { "<leader>fR", function() Snacks.picker.recent({ filter = { cwd = true } }) end, desc = "Recent (cwd)" },
      { "<leader>gb", function() Snacks.picker.git_branches() end, desc = "Git Branches" },
      { "<leader>gl", function() Snacks.picker.git_log() end, desc = "Git Log" },
      { "<leader>gL", function() Snacks.picker.git_log_line() end, desc = "Git Log (Line)" },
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
        "bash", "c", "cmake", "cpp", "dockerfile", "go", "gomod", "javascript",
        "json", "latex", "lua", "markdown", "markdown_inline", "python",
        "terraform", "tsx", "typescript", "vim", "vimdoc", "yaml",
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

  -- Git diff signs
  {
    "echasnovski/mini.diff",
    event = { "BufReadPost", "BufNewFile" },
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
