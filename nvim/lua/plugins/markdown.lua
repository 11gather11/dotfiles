---@module 'lazy'

-- Rules markdownlint applies when a repository has no config of its own.
local markdownlint_config = vim.fn.stdpath("config") .. "/markdownlint.jsonc"

-- Each Neovim gets its own port, so two editors can preview at once.
local preview_port = 5500 + vim.uv.os_getpid() % 500

-- Toggle a live preview, in the default browser, of the markdown being edited.
local function toggle_preview()
  local lp = require("livepreview")
  local utils = require("livepreview.utils")

  if lp.is_running() then
    lp.close()
    return
  end

  -- The focused window may be the explorer rather than the markdown, so fall
  -- back to a markdown buffer that is open, as live-preview itself does.
  local file = vim.api.nvim_buf_get_name(0)
  if not utils.supported_filetype(file) then
    file = utils.find_supported_buf()
  end
  if not file then
    vim.notify("No markdown buffer to preview", vim.log.levels.WARN)
    return
  end

  require("livepreview.config").set({
    port = preview_port,
    dynamic_root = true,
    browser = "default",
  })
  vim.cmd.LivePreview({ args = { "start", file } })
end

return {
  -- Replaced by live-preview.nvim below, which is still maintained.
  { "iamcco/markdown-preview.nvim", enabled = false },
  {
    "brianhuster/live-preview.nvim",
    cmd = "LivePreview",
    keys = {
      -- Not limited to markdown buffers, so it also works with the explorer
      -- focused.
      { "<leader>cp", toggle_preview, desc = "Markdown Preview" },
    },
    -- live-preview has no theme option, so the theme is spliced into the
    -- page it builds.
    config = function()
      local template = require("livepreview.template")
      local theme = table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/markdown-preview-theme.html"), "\n")
      local md2html = template.md2html
      template.md2html = function(md)
        return (md2html(md):gsub("</head>", function()
          return theme .. "</head>"
        end, 1))
      end
    end,
  },
  -- The editor shows markdown as source; the preview is where it is read
  -- rendered. <leader>um still turns rendering on in the editor.
  {
    "MeanderingProgrammer/render-markdown.nvim",
    opts = { enabled = false },
  },
  {
    "stevearc/conform.nvim",
    opts = {
      -- The markdown extra formats with prettier first, which nothing here
      -- installs. This repository formats markdown with oxfmt through treefmt,
      -- so formatting on save runs the same formatter the pre-commit hook does.
      -- The extra's other two are kept: each only runs when its condition in
      -- the extra holds.
      formatters_by_ft = {
        ["markdown"] = { "oxfmt", "markdownlint-cli2", "markdown-toc" },
        ["markdown.mdx"] = { "oxfmt", "markdownlint-cli2", "markdown-toc" },
      },
      formatters = {
        ["markdownlint-cli2"] = {
          prepend_args = { "--config", markdownlint_config },
        },
      },
    },
  },
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters = {
        -- Replaces nvim-lint's args rather than using prepend_args, which
        -- LazyVim appends after them.
        ["markdownlint-cli2"] = {
          args = { "--config", markdownlint_config, "-" },
        },
      },
    },
  },
}
