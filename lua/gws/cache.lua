-- Simple TTL cache for API responses
local M = {}

local config = require("gws.config")

---@type table<string, { value: any, expires_at: number }>
local store = {}

--- Get a cached value
---@param key string
---@return any|nil value nil if not cached or expired
function M.get(key)
  local entry = store[key]
  if not entry then
    return nil
  end
  if os.time() > entry.expires_at then
    store[key] = nil
    return nil
  end
  return entry.value
end

--- Set a cached value
---@param key string
---@param value any
---@param ttl? number TTL in seconds (uses config default if not specified)
function M.set(key, value, ttl)
  if not config.get().cache.enabled then
    return
  end
  ttl = ttl or config.get().cache.ttl
  store[key] = {
    value = value,
    expires_at = os.time() + ttl,
  }
end

--- Invalidate a specific cache key
---@param key string
function M.invalidate(key)
  store[key] = nil
end

--- Clear all cached values
function M.clear()
  store = {}
end

return M
