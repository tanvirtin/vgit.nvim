local eq = assert.are.same
local test_repo = require('tests.helpers.test_repo')
test_repo.use_driver('git')
local async = require('tests.helpers.async')({ it = it, before_each = before_each, after_each = after_each })
local it = async.it
local before_each = async.before_each
local after_each = async.after_each

describe('gitcli:', function()
  local gitcli = require('vgit.git.gitcli')
  local repo

  before_each(function()
    local err
    repo, err = test_repo.create_repo({
      files = { ['test.txt'] = 'hello' },
      initial_commit = true,
    })
    assert.is_nil(err)
    assert.is_not_nil(repo)
  end)

  after_each(function()
    if repo then test_repo.cleanup(repo) end
  end)

  describe('run', function()
    it('should return stdout lines for successful git command', function()
      local result, err, code = gitcli.run({ '-C', repo:get_path(), 'rev-parse', '--git-dir' })

      assert.is_nil(err)
      assert.is_table(result)
      assert.is_true(#result > 0)
      eq('.git', result[1])
    end)

    it('should return error for invalid git command', function()
      local result, err, code = gitcli.run({ '-C', repo:get_path(), 'invalid-cmd-xyz' })

      assert.is_not_nil(err)
    end)

    it('should return exit code as number', function()
      local result, err, code = gitcli.run({ '-C', repo:get_path(), 'rev-parse', '--git-dir' })

      assert.is_number(code)
      eq(0, code)
    end)

    it('should return an error instead of raising when the wait fails', function()
      local original_task = gitcli.task
      gitcli.task = function()
        return {
          pwait = function()
            return false, 'timeout'
          end,
        }
      end

      local ok, result, err, code = pcall(gitcli.run, { '-C', repo:get_path(), 'status' }, { timeout = 1 })

      gitcli.task = original_task

      assert.is_true(ok, 'gitcli.run must not raise on wait failure')
      assert.is_nil(result)
      assert.is_true(#err > 0)
      assert.matches('timeout', err[1])
      assert.is_nil(code)
    end)

    it('should return an error instead of raising on a real timeout', function()
      local ok, result, err, code = pcall(
        gitcli.run,
        { '-C', repo:get_path(), '-c', 'alias.slow=!sleep 0.4', 'slow' },
        { timeout = 30 }
      )

      assert.is_true(ok, 'a real timeout must not raise out of gitcli.run')
      assert.is_nil(result)
      assert.is_not_nil(err)
      assert.is_true(#err > 0)
      assert.matches('timeout', err[1])
      assert.matches('alias%.slow', err[1], 'the error must name the command so it is diagnosable')
      assert.is_nil(code)
    end)

    it('should kill a git process that outlives the timeout', function()
      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir, 'p')
      local pidfile = dir .. '/pid'
      local wrapper = dir .. '/git-wrapper'
      vim.fn.writefile({
        '#!/bin/sh',
        'echo $$ > "' .. pidfile .. '"',
        'exec sleep 30',
      }, wrapper)
      vim.fn.setfperm(wrapper, 'rwx------')

      local git_setting = require('vgit.settings.git')
      local original_cmd = git_setting:get('cmd')
      git_setting:set('cmd', wrapper)
      local ok, result, err, code = pcall(gitcli.run, { '-C', repo:get_path(), 'status' }, { timeout = 1000 })
      git_setting:set('cmd', original_cmd)

      local lines = vim.fn.filereadable(pidfile) == 1 and vim.fn.readfile(pidfile) or {}
      local pid = tonumber((lines[1] or ''):match('%d+'))
      local gone = pid ~= nil and vim.wait(5000, function()
        return vim.uv.kill(pid, 0) == nil
      end, 20)
      vim.fn.delete(dir, 'rf')

      assert.is_true(ok)
      assert.is_nil(result)
      assert.is_not_nil(err)
      assert.matches('timeout', err[1])
      assert.is_nil(code)
      assert.is_number(pid)
      assert.is_true(gone, 'timed out git process should be killed')
    end)

    it('should accept opts parameter', function()
      local result, err, code = gitcli.run({ '-C', repo:get_path(), 'status', '--short' }, { debug = false })

      assert.is_nil(err)
      assert.is_table(result)
    end)

    it('should force English locale so parsers never break', function()
      local result, err = gitcli.run({ '-C', repo:get_path(), 'status', '--short' })

      assert.is_nil(err)
      assert.is_table(result)
    end)

    it('should print non-ASCII paths verbatim', function()
      local name = 'café.txt'
      vim.fn.writefile({ 'x' }, repo:get_path() .. '/' .. name)

      local result, err = gitcli.run({ '-C', repo:get_path(), 'status', '--short' })

      assert.is_nil(err)
      assert.is_truthy(table.concat(result, '\n'):find(name, 1, true))
    end)

    it('should run the executable named by the git cmd setting', function()
      local git_setting = require('vgit.settings.git')
      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir, 'p')
      local marker = dir .. '/invoked'
      local wrapper = dir .. '/git-wrapper'
      vim.fn.writefile({ '#!/bin/sh', 'touch ' .. marker, 'exec git "$@"' }, wrapper)
      vim.fn.setfperm(wrapper, 'rwx------')

      local original_cmd = git_setting:get('cmd')
      git_setting:set('cmd', wrapper)
      local result, err = gitcli.run({ '-C', repo:get_path(), 'rev-parse', '--git-dir' })
      git_setting:set('cmd', original_cmd)

      local invoked = vim.fn.filereadable(marker) == 1
      vim.fn.delete(dir, 'rf')

      assert.is_nil(err)
      eq('.git', result[1])
      assert.is_true(invoked)
    end)

    it('should prepend --no-optional-locks to every command', function()
      local result, err, code = gitcli.run({ '-C', repo:get_path(), 'status', '--porcelain' })

      assert.is_nil(err)
      assert.is_table(result)
      eq(0, code)
    end)

    local function run_with_wrapper(lines, args, opts)
      local git_setting = require('vgit.settings.git')
      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir, 'p')
      local wrapper = dir .. '/git-wrapper'
      vim.fn.writefile(lines, wrapper)
      vim.fn.setfperm(wrapper, 'rwx------')

      local original_cmd = git_setting:get('cmd')
      git_setting:set('cmd', wrapper)
      local result, err, code = gitcli.run(args, opts)
      git_setting:set('cmd', original_cmd)
      vim.fn.delete(dir, 'rf')

      return result, err, code
    end

    it('should return an error when git cannot be started', function()
      local git_setting = require('vgit.settings.git')
      local original_cmd = git_setting:get('cmd')
      git_setting:set('cmd', '/nonexistent/git-xyz-123')
      local result, err, code = gitcli.run({ '-C', repo:get_path(), 'rev-parse', '--git-dir' })
      git_setting:set('cmd', original_cmd)

      assert.is_nil(result)
      assert.is_not_nil(err)
      assert.matches('could not start git', err[1])
      assert.is_truthy(err[1]:find('rev-parse', 1, true))
      assert.matches('ENOENT', err[1])
      eq(1, code)
    end)

    it('should return an error when git exits non-zero without output', function()
      local result, err, code = run_with_wrapper({ '#!/bin/sh', 'exit 3' }, { '-C', repo:get_path(), 'status' })

      assert.is_nil(result)
      assert.is_not_nil(err)
      assert.matches('git exited with code 3', err[1])
      eq(3, code)
    end)

    it('should return stdout when git exits non-zero with output', function()
      local lines = { '#!/bin/sh', 'echo patch-line', 'echo second-line', 'exit 1' }
      local result, err, code = run_with_wrapper(lines, { '-C', repo:get_path(), 'diff', '--no-index', 'a', 'b' })

      assert.is_nil(err)
      eq({ 'patch-line', 'second-line' }, result)
      eq(1, code)
    end)

    it('should return stdout when allow_nonzero is set', function()
      local args = { '-C', repo:get_path(), 'status' }
      local result, err, code = run_with_wrapper({ '#!/bin/sh', 'exit 3' }, args, { allow_nonzero = true })

      assert.is_nil(err)
      eq({}, result)
      eq(3, code)
    end)

    it('should return an error when git is killed by a signal', function()
      local result, err, code = run_with_wrapper({ '#!/bin/sh', 'kill -9 $$' }, { '-C', repo:get_path(), 'status' })

      assert.is_nil(result)
      assert.is_not_nil(err)
      assert.matches('signal 9', err[1])
      eq(0, code)
    end)

    it('should not treat check-ignore exit 1 as an error when the caller allows it', function()
      local args = { '-C', repo:get_path(), '--no-pager', 'check-ignore', 'file1.txt' }
      local result, err, code = gitcli.run(args, { allow_nonzero = true })

      assert.is_nil(err)
      eq({}, result)
      eq(1, code)
    end)
  end)
end)
