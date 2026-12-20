if vim.async then return vim.async end

-- The subset of vim.async used by VGit on Neovim 0.10–0.12.
local runtime = {}
local Task = {}
Task.__index = Task

local function pack(...)
  return { n = select('#', ...), ... }
end

function Task:completed()
  return self.result ~= nil
end

function Task:on_complete(callback)
  local result = self.result
  if not result then
    table.insert(self.callbacks, callback)
  elseif result[1] then
    callback(nil, unpack(result, 2, result.n))
  else
    callback(result[2])
  end
  return self
end

function Task:finish(result)
  self.result = result
  self.handle = nil
  local callbacks = self.callbacks
  self.callbacks = {}
  for _, callback in ipairs(callbacks) do
    self:on_complete(callback)
  end
end

function Task:close()
  if self.result then return end
  local handle = self.handle
  self:finish({ false, 'cancelled', n = 2 })
  if handle and type(handle.close) == 'function' then handle:close() end
end

function Task:detach()
  return self
end

function Task:pwait(timeout)
  if not self.result then
    local ok = vim.wait(timeout or 2147483647, function()
      return self:completed()
    end, 1)
    if not ok then return false, 'timeout' end
  end
  return unpack(self.result, 1, self.result.n)
end

function runtime.run(fn)
  local task = setmetatable({ callbacks = {} }, Task)
  local thread = coroutine.create(function()
    return fn()
  end)
  local function resume(...)
    if task.result then return end
    local result = pack(coroutine.resume(thread, ...))
    if coroutine.status(thread) == 'dead' then
      task:finish(result)
      return
    end
    -- Register after yielding so even synchronous callbacks can resume us.
    local called = false
    local ok, handle = pcall(result[2], function(...)
      if called then return end
      called = true
      resume(...)
    end)
    if not ok then
      if called then error(handle, 0) end
      task:finish({ false, handle, n = 2 })
    elseif not called then
      task.handle = handle
    end
  end
  resume()
  return task
end

function runtime.await(argc, fn, ...)
  if type(argc) == 'function' then return coroutine.yield(argc) end
  local args = { ... }
  return coroutine.yield(function(done)
    args[argc] = done
    return fn(unpack(args, 1, argc))
  end)
end

function runtime.pawait(task)
  if not task:completed() then runtime.await(function(done)
    task:on_complete(done)
  end) end
  return task:pwait(0)
end

function runtime.semaphore(limit)
  assert(limit > 0, 'concurrency must be positive')
  local queue = {}
  local semaphore = {}
  function semaphore:with(fn)
    if limit == 0 then
      runtime.await(function(done)
        table.insert(queue, done)
      end)
    else
      limit = limit - 1
    end
    local ok, result = pcall(fn)
    if #queue > 0 then
      vim.schedule(table.remove(queue, 1))
    else
      limit = limit + 1
    end
    if not ok then error(result, 0) end
    return result
  end
  return semaphore
end

return runtime
