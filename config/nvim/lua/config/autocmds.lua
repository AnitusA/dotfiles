-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Autosave: write the buffer shortly after edits stop (no plugin needed).
-- Saves named, modifiable, normal-file buffers only; skips recordings,
-- terminals/popups (buftype ~= "") and unnamed scratch buffers.
do
  local debounce_ms = 1000
  local timer = vim.uv.new_timer()

  local function save_buffer(buf)
    if not vim.api.nvim_buf_is_valid(buf) or not vim.bo[buf].modified then
      return
    end
    if vim.bo[buf].readonly or not vim.bo[buf].modifiable or vim.bo[buf].buftype ~= "" then
      return
    end
    if vim.api.nvim_buf_get_name(buf) == "" then
      return
    end
    vim.api.nvim_buf_call(buf, function()
      vim.cmd("silent write")
    end)
  end

  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "InsertLeave" }, {
    group = vim.api.nvim_create_augroup("user_autosave", { clear = true }),
    callback = function(args)
      if vim.fn.reg_recording() ~= "" then
        return
      end
      timer:stop()
      local buf = args.buf
      timer:start(debounce_ms, 0, function()
        vim.schedule(function()
          save_buffer(buf)
        end)
      end)
    end,
  })
end
