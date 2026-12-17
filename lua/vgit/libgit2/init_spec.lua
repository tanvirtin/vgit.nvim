local libgit2 = require('vgit.libgit2')
local libgit2_setting = require('vgit.settings.libgit2')

local eq = assert.are.same

describe('libgit2:', function()
  local enabled = libgit2_setting:get('enabled')

  after_each(function()
    libgit2_setting:set('enabled', enabled)
  end)

  describe('register_module', function()
    if vim.env.VGIT_LIBGIT2_PATH then
      it('loads the native backend and reads the checkout', function()
        libgit2_setting:set('enabled', true)
        local ok, err = libgit2.register_module(vim.env.VGIT_LIBGIT2_PATH)
        assert.is_true(ok, vim.inspect(err))
        finally(function()
          libgit2.shutdown()
        end)

        local repo = require('vgit.libgit2.git_repo')
        local conflict = require('vgit.libgit2.git_conflict')
        local root = vim.fn.getcwd()
        assert.matches('^1%.9%.', libgit2.version)
        assert.is_table(libgit2.features())
        eq(root, repo.discover(root .. '/README.md'))
        assert.is_true(repo.has(root, 'README.md'))
        assert.is_false(repo.ignores(root, 'README.md'))
        assert.is_false(conflict.has_conflict(root, 'README.md'))
      end)
    end

    it('should return an error and stay uninitialized when ffi.load fails', function()
      libgit2_setting:set('enabled', true)
      local path = vim.fn.tempname()
      vim.fn.writefile({ 'not a shared library' }, path)

      local result, err = libgit2.register_module(path)

      eq(result, nil)
      assert.is_table(err)
      assert.is_truthy(err[1])
      assert.is_true(vim.startswith(err[1], 'could not load libgit2 from ' .. path .. ': '))
      assert.is_false(libgit2.initialized)
      assert.is_false(libgit2.is_enabled())

      vim.fn.delete(path)
    end)
  end)

  it('should return an error when the library lacks the init symbol', function()
    local cli = libgit2.cli
    libgit2.cli = setmetatable({}, {
      __index = function()
        error('missing init symbol')
      end,
    })
    local ok, result, err = pcall(libgit2._start_library)
    libgit2.cli = cli

    assert.is_true(ok)
    assert.is_nil(result)
    assert.matches('missing init symbol', err)
  end)

  describe('_verify_version', function()
    it('accepts 1.9.8', function()
      local cli = libgit2.cli
      libgit2.cli = {
        git_libgit2_version = function(major, minor, rev)
          major[0], minor[0], rev[0] = 1, 9, 8
        end,
      }
      local ok, version = libgit2._verify_version()
      libgit2.cli = cli
      assert.is_true(ok)
      eq('1.9.8', version)
    end)

    it('should reject a libgit2 version with a different major.minor', function()
      local cli = libgit2.cli
      libgit2.cli = {
        git_libgit2_version = function(major, minor, rev)
          major[0] = 1
          minor[0] = 3
          rev[0] = 0
        end,
      }

      local result, err = libgit2._verify_version()

      eq(result, nil)
      assert.is_truthy(err:match('expected version 1%.9%.x, found 1%.3%.0'))
      libgit2.cli = cli
    end)
  end)
end)
