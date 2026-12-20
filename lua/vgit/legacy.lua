local lazy = require('vgit.core.lazy')

local router = lazy('vgit.cli.router')
local console = lazy('vgit.core.console')

local legacy = {}

legacy.REMOVAL_VERSION = 'v3.0.0'

legacy.SETTINGS = {
  diff_preview = {
    setting = 'file_diff_view',
    options = {},
    keymaps = {
      buffer_stage = 'stage',
      buffer_unstage = 'unstage',
      reset = 'reset',
      buffer_hunk_stage = 'stage_hunk',
      buffer_hunk_unstage = 'unstage_hunk',
      buffer_hunk_reset = 'reset_hunk',
      toggle_view = 'toggle_view',
    },
  },
  project_diff_preview = {
    setting = 'status_diff_view',
    options = { hunk_alignment = 'hunk_alignment' },
    keymaps = {
      toggle_focus = 'toggle_focus',
      commit = 'commit',
      buffer_stage = 'stage',
      buffer_unstage = 'unstage',
      buffer_reset = 'reset',
      buffer_hunk_stage = 'stage_hunk',
      buffer_hunk_unstage = 'unstage_hunk',
      buffer_hunk_reset = 'reset_hunk',
      stage_all = 'stage_all',
      unstage_all = 'unstage_all',
      reset_all = 'reset_all',
      next = 'next_file',
      previous = 'previous_file',
    },
  },
  project_stash_preview = {
    setting = 'stash_view',
    options = {},
    keymaps = {
      add = 'add',
      apply = 'apply',
      pop = 'pop',
      drop = 'drop',
      clear = 'clear',
    },
  },
  project_commit_preview = {
    setting = 'status_diff_view',
    options = {},
    keymaps = { save = 'commit_confirm' },
  },
  project_logs_preview = {
    setting = 'commit_picker',
    options = {},
    keymaps = { next = 'next', previous = 'previous' },
  },
}

legacy.COMMANDS = {
  buffer_hunk_preview = function()
    return { 'hunk' }
  end,
  buffer_diff_preview = function()
    return { 'diff', '--buffer' }
  end,
  buffer_blame_preview = function()
    return { 'blame' }
  end,
  buffer_history_preview = function()
    return { 'log', '--buffer' }
  end,
  project_diff_preview = function()
    return { 'status', '--preview' }
  end,
  project_logs_preview = function()
    return { 'log', '--preview' }
  end,
  project_stash_preview = function()
    return { 'stash', '--preview' }
  end,
  project_commit_preview = function()
    return { 'commit' }
  end,
  project_commits_preview = function(...)
    local args = { 'show' }
    local files = {}
    for _, arg in ipairs({ ... }) do
      local filename = arg:match('^%-%-filename=(.+)$')
      if filename then
        files[#files + 1] = filename
      elseif not arg:match('^%-') then
        args[#args + 1] = arg
      end
    end
    if #files > 0 then vim.list_extend(args, { '--', unpack(files) }) end
    return args
  end,
  toggle_tracing = function()
    return { 'debug', console.debug.is_enabled() and 'off' or 'on' }
  end,
}

function legacy.translate_range(args)
  local name = args[1]
  if name ~= 'buffer_history_preview' and name ~= 'buffer_blame_preview' then return args end
  local command = legacy.COMMANDS[name]()[1]
  return { command, unpack(args, 2) }
end

function legacy.build_commands()
  local commands = {}

  for name, build_args in pairs(legacy.COMMANDS) do
    commands[name] = function(...)
      local args = build_args(...)
      legacy._warn_deprecated(name, ':VGit ' .. table.concat(args, ' '))
      router.execute(args)
    end
  end

  return commands
end

function legacy.translate_settings(settings)
  if not settings then return settings end

  local translated = vim.deepcopy(settings)
  local ignored = {}

  for name, spec in pairs(legacy.SETTINGS) do
    local old_setting = settings[name]

    if old_setting ~= nil then
      translated[name] = nil
      legacy._warn_deprecated('settings.' .. name, spec.setting and 'settings.' .. spec.setting or nil)

      local converted = legacy._convert_setting(name, spec, old_setting, ignored)
      if spec.setting then
        translated[spec.setting] = vim.tbl_deep_extend('force', converted, translated[spec.setting] or {})
      end
    end
  end

  legacy._warn_ignored(ignored)

  return translated
end

function legacy._convert_setting(name, spec, old_setting, ignored)
  local converted = {}
  if type(old_setting) ~= 'table' then return converted end

  for key, value in pairs(old_setting) do
    local path = 'settings.' .. name .. '.' .. key

    if key == 'keymaps' and type(value) == 'table' then
      converted.keymaps = legacy._convert_keymaps(path, spec, value, ignored)
    elseif spec.options[key] then
      converted[spec.options[key]] = value
    else
      ignored[#ignored + 1] = path
    end
  end

  return converted
end

function legacy._convert_keymaps(path, spec, old_keymaps, ignored)
  local keymaps = {}

  for action, mapping in pairs(old_keymaps) do
    local new_action = spec.keymaps[action]

    if new_action then
      keymaps[new_action] = mapping
    else
      ignored[#ignored + 1] = path .. '.' .. action
    end
  end

  return keymaps
end

function legacy._warn_deprecated(name, alternative)
  vim.deprecate(name, alternative, legacy.REMOVAL_VERSION, 'vgit', false)
end

function legacy._warn_ignored(ignored)
  if #ignored == 0 then return end

  table.sort(ignored)
  vim.notify_once(
    'VGit: these settings have no equivalent and are ignored:\n  ' .. table.concat(ignored, '\n  '),
    vim.log.levels.WARN
  )
end

return legacy
