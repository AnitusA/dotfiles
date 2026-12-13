-- OpenCode + Codex inside Neovim via Sidekick's CLI terminal.
-- <leader>o* prefix: <leader>a* is already taken by ClaudeCode/Avante/CopilotChat,
-- and <leader>x* is Trouble diagnostics.
-- See :Sidekick cli select, :checkhealth sidekick
return {
  "folke/sidekick.nvim",
  optional = true,
  keys = function(_, keys)
    -- Drop the LazyVim sidekick extra's <leader>a* maps (they collide with
    -- the other AI extras). Keeps <tab> (Copilot NES) and <c-.> (focus CLI).
    keys = vim.tbl_filter(function(key)
      return not (key[1] and key[1]:sub(1, 9) == "<leader>a")
    end, keys)
    vim.list_extend(keys, {
      { "<leader>o", "", desc = "+opencode/codex", mode = { "n", "v" } },
      {
        "<leader>oo",
        function()
          require("sidekick.cli").toggle({ name = "opencode" })
        end,
        desc = "Toggle OpenCode",
      },
      {
        "<leader>oc",
        function()
          require("sidekick.cli").toggle({ name = "codex" })
        end,
        desc = "Toggle Codex",
      },
      {
        "<leader>os",
        function()
          require("sidekick.cli").select()
        end,
        desc = "Select AI CLI",
      },
      {
        "<leader>of",
        function()
          require("sidekick.cli").focus()
        end,
        desc = "Focus AI CLI",
      },
      {
        "<leader>oh",
        function()
          require("sidekick.cli").hide()
        end,
        desc = "Hide AI CLI",
      },
      {
        "<leader>od",
        function()
          require("sidekick.cli").close()
        end,
        desc = "Detach AI CLI",
      },
      {
        "<leader>op",
        function()
          require("sidekick.cli").prompt()
        end,
        desc = "AI CLI Prompt",
        mode = { "n", "x" },
      },
      {
        "<leader>ot",
        function()
          require("sidekick.cli").send({ msg = "{this}" })
        end,
        desc = "Send This to AI CLI",
        mode = { "x", "n" },
      },
      {
        "<leader>oF",
        function()
          require("sidekick.cli").send({ msg = "{file}" })
        end,
        desc = "Send File to AI CLI",
      },
      {
        "<leader>ov",
        function()
          require("sidekick.cli").send({ msg = "{selection}" })
        end,
        desc = "Send Selection to AI CLI",
        mode = { "x" },
      },
    })
    return keys
  end,
}
