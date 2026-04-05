-- Authentication check and ensure
local M = {}

local cli = require("gws.cli")

--- Check if gws is authenticated
---@param callback fun(result: { authenticated: boolean, error: string|nil })
function M.check(callback)
  cli.run({ "auth", "status" }, {}, function(result)
    if result.ok then
      callback({ authenticated = true, error = nil })
    else
      local is_auth_error = result.error and result.error.code == "auth_error"
      callback({
        authenticated = false,
        error = is_auth_error and nil or (result.error and result.error.message),
      })
    end
  end)
end

--- Ensure authentication, prompting login if needed
---@param callback fun(ok: boolean) Called with true if authenticated
function M.ensure(callback)
  M.check(function(result)
    if result.authenticated then
      callback(true)
      return
    end

    if result.error then
      vim.notify("[gws.nvim] Auth error: " .. result.error, vim.log.levels.ERROR)
      callback(false)
      return
    end

    vim.ui.select({ "Yes", "No" }, {
      prompt = "[gws.nvim] Not authenticated. Run `gws auth login`?",
    }, function(choice)
      if choice ~= "Yes" then
        callback(false)
        return
      end

      vim.notify("[gws.nvim] Running gws auth login...", vim.log.levels.INFO)
      cli.run({ "auth", "login" }, {}, function(login_result)
        if login_result.ok then
          vim.notify("[gws.nvim] Authentication successful", vim.log.levels.INFO)
          callback(true)
        else
          vim.notify(
            "[gws.nvim] Authentication failed: " .. (login_result.error and login_result.error.message or "unknown"),
            vim.log.levels.ERROR
          )
          callback(false)
        end
      end)
    end)
  end)
end

return M
