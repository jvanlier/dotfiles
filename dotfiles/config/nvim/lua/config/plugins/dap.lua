-- Visual debugger (replaces the ideavimrc Debug/Run maps).

return {
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      "mfussenegger/nvim-dap-python",
      "rcarriga/nvim-dap-ui",
      "nvim-neotest/nvim-nio",  -- required by nvim-dap-ui v4+
    },
    keys = {
      { "<leader>db", "<cmd>DapToggleBreakpoint<cr>",           desc = "Toggle breakpoint" },
      { "<leader>dc", "<cmd>DapContinue<cr>",                   desc = "Continue / start debug" },
      { "<leader>dr", "<cmd>DapToggleRepl<cr>",                 desc = "Toggle REPL" },
      { "<leader>du", function() require("dapui").toggle() end, desc = "Toggle DAP UI" },
      { "<leader>dd", "<cmd>DapContinue<cr>",                   desc = "Debug (continue)" },
    },
    config = function()
      local dap = require("dap")
      local dapui = require("dapui")

      dapui.setup()

      dap.listeners.after.event_initialized["dapui_config"] = function() dapui.open() end
      dap.listeners.before.event_terminated["dapui_config"] = function() dapui.close() end
      dap.listeners.before.event_exited["dapui_config"] = function() dapui.close() end

      -- uv supplies debugpy without adding it to the project's dependencies.
      require("dap-python").setup("uv")
    end,
  },
}
