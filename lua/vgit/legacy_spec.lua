local eq = assert.are.same

describe('legacy:', function()
  local save_package, restore_packages = require('tests.helpers.package_mock').create()
  local legacy, deprecations, notifications, routed
  local original_deprecate, original_notify_once

  before_each(function()
    deprecations, notifications, routed = {}, {}, {}

    original_deprecate = vim.deprecate
    original_notify_once = vim.notify_once
    vim.deprecate = function(name, alternative)
      deprecations[#deprecations + 1] = { name, alternative }
    end
    vim.notify_once = function(msg)
      notifications[#notifications + 1] = msg
    end

    save_package('vgit.cli.router')
    package.loaded['vgit.cli.router'] = {
      execute = function(args)
        routed[#routed + 1] = args
      end,
    }

    package.loaded['vgit.legacy'] = nil
    legacy = require('vgit.legacy')
  end)

  after_each(function()
    vim.deprecate = original_deprecate
    vim.notify_once = original_notify_once
    restore_packages()
    package.loaded['vgit.legacy'] = nil
  end)

  describe('translate_settings', function()
    it('keeps every v1 preview action and its default key', function()
      -- Defaults from main at 2598a88f. Catch removed actions as well as remapped keys.
      local defaults = {
        project_diff_preview = {
          keymaps = {
            buffer_hunk_reset = 'gr',
            buffer_hunk_stage = 'gs',
            buffer_hunk_unstage = 'gu',
            buffer_reset = 'r',
            buffer_stage = 's',
            buffer_unstage = 'u',
            commit = 'C',
            next = 'J',
            previous = 'K',
            reset_all = 'R',
            stage_all = 'S',
            toggle_focus = '<Tab>',
            unstage_all = 'U',
          },
        },
        project_logs_preview = {
          keymaps = {
            next = '=',
            previous = '-',
          },
        },
        project_stash_preview = {
          keymaps = {
            add = 'A',
            apply = 'a',
            clear = 'C',
            drop = 'd',
            pop = 'p',
          },
        },
        project_commit_preview = {
          keymaps = {
            save = 'S',
          },
        },
        diff_preview = {
          keymaps = {
            buffer_hunk_reset = 'r',
            buffer_hunk_stage = 's',
            buffer_hunk_unstage = 'u',
            buffer_stage = 'S',
            buffer_unstage = 'U',
            reset = 'R',
            toggle_view = 't',
          },
        },
      }

      local settings = legacy.translate_settings(defaults)
      eq({}, notifications)
      for name, config in pairs(defaults) do
        local spec = legacy.SETTINGS[name]
        local keys = require('vgit.settings.' .. spec.setting):get('keymaps')
        for action, expected in pairs(config.keymaps) do
          local target = spec.keymaps[action]
          eq(expected, settings[spec.setting].keymaps[target])
          eq(expected, require('vgit.core.keymap').get_key(keys[target]), name .. '.' .. action)
        end
      end
    end)

    it('should leave settings without legacy keys untouched and silent', function()
      local settings = { live_blame = { enabled = false } }

      eq(settings, legacy.translate_settings(settings))
      eq({}, deprecations)
      eq({}, notifications)
    end)

    it('should move diff_preview keymaps onto file_diff_view', function()
      local translated = legacy.translate_settings({
        diff_preview = {
          keymaps = {
            buffer_stage = 'S',
            buffer_hunk_stage = { key = 'gs', desc = 'Stage hunk' },
            toggle_view = 'T',
          },
        },
      })

      eq({
        file_diff_view = {
          keymaps = {
            stage = 'S',
            stage_hunk = { key = 'gs', desc = 'Stage hunk' },
            toggle_view = 'T',
          },
        },
      }, translated)
      eq({ { 'settings.diff_preview', 'settings.file_diff_view' } }, deprecations)
    end)

    it('should merge project diff and commit preview settings into status_diff_view', function()
      local translated = legacy.translate_settings({
        project_diff_preview = {
          hunk_alignment = 'bottom',
          keymaps = { buffer_hunk_reset = 'gr', reset_all = 'R', next = 'n', previous = 'p' },
        },
        project_commit_preview = { keymaps = { save = 'S' } },
      })

      eq({
        status_diff_view = {
          hunk_alignment = 'bottom',
          keymaps = {
            reset_hunk = 'gr',
            reset_all = 'R',
            next_file = 'n',
            previous_file = 'p',
            commit_confirm = 'S',
          },
        },
      }, translated)
    end)

    it('should let the v2 setting win over its legacy equivalent', function()
      local translated = legacy.translate_settings({
        project_stash_preview = { keymaps = { add = 'A', clear = 'C' } },
        stash_view = { keymaps = { add = 'n' } },
      })

      eq({ keymaps = { add = 'n', clear = 'C' } }, translated.stash_view)
    end)

    it('preserves focus and log pagination mappings', function()
      local translated = legacy.translate_settings({
        project_logs_preview = { keymaps = { next = '=', previous = '-' } },
        project_diff_preview = { keymaps = { toggle_focus = '<Tab>' } },
      })

      eq({ next = '=', previous = '-' }, translated.commit_picker.keymaps)
      eq('<Tab>', translated.status_diff_view.keymaps.toggle_focus)
      eq({}, notifications)
    end)

    it('reports unknown options together', function()
      legacy.translate_settings({ project_logs_preview = { unknown = true, other = true } })
      eq(1, #notifications)
      assert.matches('project_logs_preview%.unknown', notifications[1])
      assert.matches('project_logs_preview%.other', notifications[1])
    end)

    it('should not mutate the user config', function()
      local settings = { diff_preview = { keymaps = { reset = 'R' } } }

      legacy.translate_settings(settings)

      eq({ diff_preview = { keymaps = { reset = 'R' } } }, settings)
    end)
  end)

  describe('build_commands', function()
    it('translates ranged previews without modifying the command arguments', function()
      local args = { 'buffer_history_preview', '--buffer' }
      eq({ 'log', '--buffer' }, legacy.translate_range(args))
      eq('buffer_history_preview', args[1])
      eq({ 'blame' }, legacy.translate_range({ 'buffer_blame_preview' }))
      eq({ 'link', 'copy' }, legacy.translate_range({ 'link', 'copy' }))
    end)

    it('should route each legacy command to its porcelain command', function()
      local commands = legacy.build_commands()

      commands.buffer_hunk_preview()
      commands.buffer_diff_preview()
      commands.buffer_blame_preview()
      commands.buffer_history_preview()
      commands.project_diff_preview()
      commands.project_logs_preview()
      commands.project_stash_preview()
      commands.project_commit_preview()
      commands.project_commits_preview('abc1234')

      eq({
        { 'hunk' },
        { 'diff', '--buffer' },
        { 'blame' },
        { 'log', '--buffer' },
        { 'status', '--preview' },
        { 'log', '--preview' },
        { 'stash', '--preview' },
        { 'commit' },
        { 'show', 'abc1234' },
      }, routed)
    end)

    it('should show every v1 commit and focus the --filename file', function()
      legacy.build_commands().project_commits_preview('--filename=/repo/a.lua', 'abc1234', 'def5678')

      eq({ { 'show', 'abc1234', 'def5678', '--', '/repo/a.lua' } }, routed)
    end)

    it('should name the replacement command in the deprecation', function()
      legacy.build_commands().buffer_blame_preview()

      eq({ { 'buffer_blame_preview', ':VGit blame' } }, deprecations)
    end)

    it('should toggle debug logging for toggle_tracing', function()
      save_package('vgit.core.console')
      local enabled = false
      package.loaded['vgit.core.console'] = {
        debug = {
          is_enabled = function()
            return enabled
          end,
        },
      }

      local commands = legacy.build_commands()
      commands.toggle_tracing()
      enabled = true
      commands.toggle_tracing()

      eq({ { 'debug', 'on' }, { 'debug', 'off' } }, routed)
    end)
  end)

  describe('vgit commands', function()
    it('should keep every v1 function on require("vgit")', function()
      package.loaded['vgit'] = nil
      local vgit = require('vgit')

      for name in pairs(legacy.COMMANDS) do
        eq('function', type(vgit[name]), name)
      end
    end)
  end)
end)
