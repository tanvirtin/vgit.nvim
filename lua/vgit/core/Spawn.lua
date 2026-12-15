local lazy = require('vgit.core.lazy')

local event = lazy('vgit.core.event')
local Object = lazy('vgit.core.Object')

local Spawn = Object:extend()

Spawn.EOF_GRACE_MS = 2000

function Spawn:constructor(spec)
  return {
    ['$spec'] = spec,
    stdout_buffer = { parts = {} },
    stderr_buffer = { parts = {} },
    _open = {},
    _finished = false,
  }
end

function Spawn:process_chunk(chunk, buffer, callback)
  if not callback or not chunk then return end

  local parts = buffer.parts
  local start = 1
  while true do
    local newline_index = chunk:find('\n', start, true)
    if not newline_index then break end

    local line = chunk:sub(start, newline_index - 1)
    if #parts > 0 then
      parts[#parts + 1] = line
      line = table.concat(parts)
      parts = {}
    end
    callback(line)
    start = newline_index + 1
  end

  if start <= #chunk then parts[#parts + 1] = chunk:sub(start) end
  buffer.parts = parts
end

function Spawn:flush(buffer, cb)
  if not cb then return end
  if #buffer.parts > 0 then cb(table.concat(buffer.parts)) end
  buffer.parts = {}
end

function Spawn:_finish_if_ready()
  if self._finished or not self._exit or next(self._open) then return end

  self._finished = true

  if self._grace and not self._grace:is_closing() then self._grace:close() end

  self:flush(self.stdout_buffer, self.spec.on_stdout)
  self:flush(self.stderr_buffer, self.spec.on_stderr)

  if self.spec.on_exit then self.spec.on_exit(self._exit.code, self._exit.signal) end
end

function Spawn:_close_pipe(pipe)
  self._open[pipe] = nil
  pipe:close()
  self:_finish_if_ready()
end

function Spawn:_end_output()
  for pipe in pairs(self._open) do
    self:_close_pipe(pipe)
  end
end

function Spawn:_on_exit(code, signal)
  self._exit = { code = code, signal = signal }

  if not self._handle:is_closing() then self._handle:close() end

  self:_finish_if_ready()

  if self._finished then return end

  self._grace = vim.uv.new_timer()
  self._grace:start(Spawn.EOF_GRACE_MS, 0, function()
    self:_end_output()
  end)
end

function Spawn:_read(pipe, buffer, callback)
  self._open[pipe] = true

  pipe:read_start(function(err, chunk)
    if not self._open[pipe] then return end
    if err or not chunk then return self:_close_pipe(pipe) end

    self:process_chunk(chunk, buffer, callback)
  end)
end

function Spawn:_write_stdin(stdin)
  if not stdin then return end

  stdin:write(self.spec.stdin)
  stdin:shutdown(function()
    stdin:close()
  end)
end

function Spawn:_fail(spawn_err, pipes)
  for _, pipe in pairs(pipes) do
    pipe:close()
  end

  if spawn_err and self.spec.on_stderr then self.spec.on_stderr(tostring(spawn_err)) end
  if self.spec.on_exit then self.spec.on_exit(1, 0, spawn_err) end

  return self
end

function Spawn:start()
  local stdin = self.spec.stdin and vim.uv.new_pipe(false) or nil
  local stdout = vim.uv.new_pipe(false)
  local stderr = vim.uv.new_pipe(false)

  local handle, spawn_err = vim.uv.spawn(
    self.spec.command,
    {
      args = self.spec.args,
      stdio = { stdin, stdout, stderr },
      cwd = self.spec.cwd,
      env = self.spec.env,
      detached = true,
    },
    event.async(function(code, signal)
      self:_on_exit(code, signal)
    end)
  )

  if not handle then return self:_fail(spawn_err, { stdin, stdout, stderr }) end

  self._handle = handle
  self:_read(stdout, self.stdout_buffer, self.spec.on_stdout)
  self:_read(stderr, self.stderr_buffer, self.spec.on_stderr)
  self:_write_stdin(stdin)

  return self
end

return Spawn
