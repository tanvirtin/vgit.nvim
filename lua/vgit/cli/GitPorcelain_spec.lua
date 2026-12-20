local GitPorcelain = require('vgit.cli.GitPorcelain')

describe('GitPorcelain:', function()
  local porcelain

  before_each(function()
    porcelain = GitPorcelain()
  end)

  describe('get_command', function()
    it('should return diff command definition', function()
      local cmd = porcelain:get_command('diff')
      assert.is_not_nil(cmd)
      assert.is_not_nil(cmd.options)
      assert.is_not_nil(cmd.options.cached)
      assert.is_not_nil(cmd.options.staged)
      assert.is_not_nil(cmd.options.buffer)
    end)

    it('should return blame command definition', function()
      local cmd = porcelain:get_command('blame')
      assert.is_not_nil(cmd)
      assert.is_not_nil(cmd.options)
      assert.is_not_nil(cmd.options.screen)
    end)

    it('only suggests flags accepted by the command parser', function()
      for _, name in ipairs({ 'blame', 'diff', 'log' }) do
        local handler = require('vgit.cli.commands.' .. name)
        for option in pairs(porcelain:get_command(name).options) do
          local flag = '--' .. option:gsub('_', '-')
          assert.are.same({}, handler.parse_args({ flag }).flags, name .. ' ' .. flag)
        end
      end
    end)

    it('should return nil for unknown command', function()
      assert.is_nil(porcelain:get_command('foobar'))
    end)

    it('should return nil for nil command', function()
      assert.is_nil(porcelain:get_command(nil))
    end)
  end)
end)
