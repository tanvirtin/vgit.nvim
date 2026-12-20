local last_error = nil

package.loaded['vgit.core.console'] = {
  error = function(msg)
    last_error = msg
  end,
}

local router = require('vgit.cli.router')

local eq = assert.are.same

describe('router:', function()
  before_each(function()
    last_error = nil
  end)

  it('uses the registered handlers for completion and dispatch', function()
    local names = router.list_commands()
    for _, name in ipairs(names) do
      assert.is_true(router.has_command(name))
      assert.are_not.same({}, vim.api.nvim_get_runtime_file('lua/vgit/cli/commands/' .. name .. '.lua', false))
    end
    eq({}, router.completions('unknown', '', true))
    eq({ '--preview' }, router.completions('stash', '--', true))
    eq({}, router.completions('stash', '--', false))
    eq({ '--buffer', '--cached', '--staged' }, router.completions('diff', '--', true))
    eq({ '--screen' }, router.completions('blame', '--', true))
  end)

  it('rejects ranges on commands that do not support them', function()
    router.execute_range({ 'status' }, 1, 2)
    eq('Ranges are supported for blame, log and link', last_error)
  end)

  it('forwards ranges without modifying the original arguments', function()
    local captured
    local original = package.loaded['vgit.cli.commands.log']
    package.loaded['vgit.cli.commands.log'] = {
      execute = function(args, range)
        captured = { args, range }
      end,
    }
    local args = { 'log', '--buffer' }
    router.execute_range(args, 3, 7)
    package.loaded['vgit.cli.commands.log'] = original
    eq({ { '--buffer' }, { 3, 7 } }, captured)
    eq('log', args[1])
  end)

  describe('execute', function()
    it('should error when args is nil', function()
      router.execute(nil)
      assert.are.equal('No command provided', last_error)
    end)

    it('should error when args is empty', function()
      router.execute({})
      assert.are.equal('No command provided', last_error)
    end)

    it('should error for an unknown command', function()
      router.execute({ 'nonexistent' })
      assert.are.equal('Unknown command: nonexistent', last_error)
    end)

    for _, cmd in ipairs(router.list_commands()) do
      describe('command: ' .. cmd, function()
        local captured_args

        before_each(function()
          captured_args = nil
          package.loaded['vgit.cli.commands.' .. cmd] = {
            execute = function(args)
              captured_args = args
            end,
          }
        end)

        after_each(function()
          package.loaded['vgit.cli.commands.' .. cmd] = nil
        end)

        it('should dispatch to the handler with no extra args', function()
          router.execute({ cmd })
          assert.is_nil(last_error)
          eq({}, captured_args)
        end)

        it('should forward extra args to the handler', function()
          router.execute({ cmd, '--cached', 'file.lua' })
          assert.is_nil(last_error)
          eq({ '--cached', 'file.lua' }, captured_args)
        end)

        it('should forward a single extra arg to the handler', function()
          router.execute({ cmd, '--staged' })
          assert.is_nil(last_error)
          eq({ '--staged' }, captured_args)
        end)
      end)
    end

    it('should error when the handler module fails to load', function()
      package.loaded['vgit.cli.commands.diff'] = { not_execute = true }

      router.execute({ 'diff' })
      assert.are.equal('Failed to load command: diff', last_error)

      package.loaded['vgit.cli.commands.diff'] = nil
    end)

    it('should error when the handler module has execute as a non-function', function()
      package.loaded['vgit.cli.commands.blame'] = { execute = 'not a function' }

      router.execute({ 'blame' })
      assert.are.equal('Failed to load command: blame', last_error)

      package.loaded['vgit.cli.commands.blame'] = nil
    end)

    it('should include the underlying error when require fails', function()
      package.loaded['vgit.cli.commands.diff'] = nil
      local saved = package.preload['vgit.cli.commands.diff']
      package.preload['vgit.cli.commands.diff'] = function()
        error('intentional test error')
      end

      router.execute({ 'diff' })
      assert.is_not_nil(last_error)
      assert.truthy(last_error:match('Failed to load command: diff'))
      assert.truthy(last_error:match('intentional test error'))

      package.preload['vgit.cli.commands.diff'] = saved
    end)
  end)
end)
