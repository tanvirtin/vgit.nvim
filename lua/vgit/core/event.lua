local lazy = require('vgit.core.lazy')
local runtime = require('vgit.core.task')

local async = lazy('vgit.core.async')
local git_repo = lazy('vgit.git.git_repo')
local utils_math = lazy('vgit.core.utils.math')

local _is_registered = false
local _augroup_created = false
local _dir_watcher_registered = false
local _watchers = {}
local WATCH_DEBOUNCE_MS = 100
-- Re-entrancy guards for event.emit, keyed by event name (see event.emit).
local _emitting = {}
local _pending = {}

local function close_handles()
  for _, state in pairs(_watchers) do
    for _, handle in pairs(state.handles) do
      pcall(function()
        handle:stop()
      end)
      pcall(function()
        handle:close()
      end)
    end
    if state.timer then
      pcall(function()
        state.timer:stop()
      end)
      pcall(function()
        state.timer:close()
      end)
    end
  end
  _watchers = {}
end

local function ensure_augroup()
  if _augroup_created then return end
  _augroup_created = true
  vim.api.nvim_create_augroup('VGitGroup', { clear = false })
end

local function safe_async_void(func)
  local call_site_trace = debug.traceback('async function defined at:', 2)

  return function(...)
    local args = { ... }
    local argc = select('#', ...)
    local handled = false

    local function error_handler(err)
      handled = true
      local error_trace = debug.traceback('', 2)
      local msg = string.format(
        '[VGit] Async Error: %s\n\n--- Error Location ---\n%s\n--- Call Site ---\n%s',
        tostring(err),
        error_trace,
        call_site_trace
      )
      vim.schedule(function()
        vim.api.nvim_err_writeln(msg)
      end)
      return err
    end

    local function protected_func()
      xpcall(function()
        func(unpack(args, 1, argc))
      end, error_handler)
    end

    runtime.run(protected_func):on_complete(function(err)
      if err ~= nil and not handled then error_handler(err) end
    end)
  end
end

local event = {
  group = 'VGitGroup',
  async = safe_async_void,
  promisify = async.wrap,
  await = async.wrap(vim.schedule, 1),
  idle = async.wrap(function(callback)
    vim.defer_fn(callback, 1)
  end, 1),
  sleep = async.wrap(function(ms, callback)
    vim.defer_fn(callback, ms)
  end, 2),
}

function event.all(funcs, opts)
  opts = opts or {}
  if not opts.max_concurrent then opts.max_concurrent = 20 end
  return async.all(funcs, opts)
end

function event.on(event_names, callback)
  ensure_augroup()
  vim.api.nvim_create_autocmd(event_names, {
    group = event.group,
    callback = event.async(callback),
  })

  return event
end

function event.buffer_on(buffer, event_name, callback)
  ensure_augroup()
  local group = event_name
  if type(event_name) == 'table' then group = '::' .. table.concat(event_name, '::') end
  group = event.group .. '::' .. group .. '::' .. buffer.bufnr
  vim.api.nvim_create_augroup(group, { clear = true })
  vim.api.nvim_create_autocmd(event_name, {
    group = group,
    buffer = buffer.bufnr,
    callback = event.async(callback),
  })

  return event
end

function event.disposable_on(event_names, callback)
  ensure_augroup()
  local uuid = utils_math.uuid()
  local event_key = event_names
  if type(event_names) == 'table' then event_key = table.concat(event_names, '::') end
  local group_name = event.group .. '::disposable::' .. event_key .. '::' .. uuid

  vim.api.nvim_create_augroup(group_name, { clear = true })
  vim.api.nvim_create_autocmd(event_names, {
    group = group_name,
    callback = callback,
  })

  local cleaned_up = false
  return function()
    if cleaned_up then return end
    cleaned_up = true
    pcall(vim.api.nvim_del_augroup_by_name, group_name)
  end
end

function event.defer(fn, ms)
  local timer = vim.uv.new_timer()
  timer:start(ms, 0, function()
    if not timer:is_closing() then timer:close() end
    vim.schedule(fn)
  end)
  return timer
end

function event.custom_on(event_name, callback)
  local uuid = utils_math.uuid()
  local group_name = event.group .. '::custom::' .. event_name .. '::' .. uuid

  vim.api.nvim_create_augroup(group_name, { clear = true })
  vim.api.nvim_create_autocmd('User', {
    group = group_name,
    pattern = event_name,
    callback = event.async(callback),
  })

  local cleaned_up = false
  return function()
    if cleaned_up then return end
    cleaned_up = true
    pcall(vim.api.nvim_del_augroup_by_name, group_name)
  end
end

function event.emit(event_name, data)
  -- A handler can synchronously pump the event loop: git calls block on
  -- `Task:pwait`, which processes queued callbacks. If another emit of the same
  -- event is queued (the fs watcher schedules one per .git write), it would run
  -- nested inside the current emit, re-enter the handlers, and nest User
  -- autocmds until Neovim raises E218. Coalesce re-entrant emits into a single
  -- trailing emit so handlers never run nested.
  if _emitting[event_name] then
    local pending = _pending[event_name]
    if pending and not vim.deep_equal(pending.data, data) then data = nil end
    _pending[event_name] = { data = data }
    return
  end

  _emitting[event_name] = true
  local ok, err = pcall(vim.api.nvim_exec_autocmds, { 'User' }, {
    pattern = event_name,
    data = data,
  })
  _emitting[event_name] = nil

  if not ok then
    _pending[event_name] = nil
    error(err, 0)
  end

  local pending = _pending[event_name]
  if pending then
    _pending[event_name] = nil
    vim.schedule(function()
      event.emit(event_name, pending.data)
    end)
  end
end

function event.debounce(fn, ms)
  local args, argc
  local cooldown = false
  local pending = false
  local timer = nil

  local function close_timer()
    if timer and not timer:is_closing() then timer:close() end
    timer = nil
  end

  local debounced = function(...)
    args = { ... }
    argc = select('#', ...)

    if cooldown then
      pending = true
      return
    end

    cooldown = true
    fn(...)

    close_timer()
    timer = vim.uv.new_timer()
    timer:start(ms, ms, function()
      if pending then
        pending = false
        vim.schedule(function()
          fn(unpack(args, 1, argc))
        end)
        return
      end

      close_timer()
      cooldown = false
    end)
  end

  local cleanup = function()
    close_timer()
    cooldown = false
    pending = false
  end

  return debounced, cleanup
end

function event.debounce_async(fn, ms)
  return event.debounce(event.async(fn), ms)
end

function event.debounce_trailing(fn, ms)
  local args, argc
  local timer = nil

  local function close_timer()
    if timer and not timer:is_closing() then timer:close() end
    timer = nil
  end

  local debounced = function(...)
    args = { ... }
    argc = select('#', ...)

    close_timer()
    timer = vim.uv.new_timer()
    timer:start(ms, 0, function()
      close_timer()
      vim.schedule(function()
        fn(unpack(args, 1, argc))
      end)
    end)
  end

  local cleanup = function()
    close_timer()
  end

  return debounced, cleanup
end

function event.debounce_trailing_async(fn, ms)
  return event.debounce_trailing(event.async(fn), ms)
end

function event._schedule_change(git_dirname, state, filename, event_name)
  local timer = state.timer
  if timer and not timer:is_closing() then
    timer:stop()
  else
    timer = vim.uv.new_timer()
    if not timer then return end
    state.timer = timer
  end

  timer:start(WATCH_DEBOUNCE_MS, 0, function()
    if not timer:is_closing() then timer:close() end
    if state.timer == timer then state.timer = nil end
    if _watchers[git_dirname] ~= state then return end

    vim.schedule(function()
      if _watchers[git_dirname] ~= state then return end
      event.emit('VGitSync', { git_dir = git_dirname, filename = filename, event_name = event_name })
    end)
  end)
end

function event._watch_path(path, git_dirname, state)
  local handle = vim.uv.new_fs_event()
  if not handle then return false end

  local ok = handle:start(path, {}, function(err, filename, event_name)
    if err then return end
    if not filename then return end
    if filename:match('index%.lock$') then return end

    event._schedule_change(git_dirname, state, filename, event_name)
  end)

  if not ok then
    handle:close()
    return false
  end

  table.insert(state.handles, handle)
  return true
end

function event.watch(git_dirname)
  if not git_dirname or _watchers[git_dirname] then return end

  local state = { handles = {}, timer = nil }
  local paths = { git_dirname }
  local refs_heads = git_dirname .. '/refs/heads'
  local refs = git_dirname .. '/refs'

  if vim.uv.fs_stat(refs_heads) then
    table.insert(paths, refs_heads)
  elseif vim.uv.fs_stat(refs) then
    table.insert(paths, refs)
  end

  for _, path in ipairs(paths) do
    event._watch_path(path, git_dirname, state)
  end

  if #state.handles == 0 then return end

  _watchers[git_dirname] = state
end

local function _start_watcher()
  close_handles()
  event.watch(git_repo.git_dir(git_repo.discover()))
end

function event.register_module()
  if _is_registered then return end
  _is_registered = true

  _start_watcher()

  event.on({ 'VimLeavePre' }, function()
    close_handles()
  end)

  if not _dir_watcher_registered then
    _dir_watcher_registered = true
    event.on({ 'DirChanged' }, function(args)
      if args.match ~= 'global' then return end
      git_repo.clear_cache()
      _start_watcher()
      event.emit('VGitDirChanged', {})
    end)
  end
end

function event.reset()
  close_handles()
  _is_registered = false
  _augroup_created = false
  _dir_watcher_registered = false
  for name in pairs(_emitting) do
    _emitting[name] = nil
  end
  for name in pairs(_pending) do
    _pending[name] = nil
  end
end

return event
