local libgit2 = require('vgit.libgit2')
local libgit2_setting = require('vgit.settings.libgit2')
local libgit2_helper = require('tests.helpers.libgit2')

local eq = assert.are.same

describe('libgit2:', function()
  local enabled = libgit2_setting:get('enabled')
  local path = libgit2_setting:get('path')
  local library_path = libgit2_helper.library_path()

  after_each(function()
    if libgit2.initialized then libgit2.shutdown() end
    libgit2_setting:set('enabled', enabled)
    libgit2_setting:set('path', path)
  end)

  describe('register_module', function()
    if library_path then
      it('loads the native backend and reads the checkout', function()
        libgit2_setting:set('enabled', true)
        local ok, err = libgit2.register_module(library_path)
        assert.is_true(ok, vim.inspect(err))
        finally(function()
          libgit2.shutdown()
        end)

        local repo = require('vgit.git.git_repo')
        local conflict = require('vgit.git.git_conflict')
        for _, adapter in ipairs({ 'git_repo', 'git_conflict', 'git_diff', 'git_hunks' }) do
          assert.is_not_nil(package.loaded['vgit.libgit2.' .. adapter], adapter)
        end
        local root = vim.fn.getcwd()
        assert.matches('^1%.', libgit2.version)
        assert.equals(library_path, libgit2.library_path)
        assert.is_table(libgit2.features())
        eq(root, repo.discover(root .. '/README.md'))
        eq(root, repo.discover(root))
        assert.is_true(repo.has(root, 'README.md'))
        assert.is_false(repo.ignores(root, 'README.md'))
        assert.is_false(conflict.has_conflict(root, 'README.md'))
      end)

      it('auto-detects the native library when no path is configured', function()
        local env_path = vim.env.VGIT_LIBGIT2_PATH
        vim.env.VGIT_LIBGIT2_PATH = nil
        libgit2_setting:set('enabled', true)
        libgit2_setting:set('path', '')

        local ok, err = libgit2.register_module()
        vim.env.VGIT_LIBGIT2_PATH = env_path

        assert.is_true(ok, vim.inspect(err))
        assert.is_string(libgit2.library_path)
        assert.is_not_nil(libgit2.version)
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
      eq(err[1], libgit2.load_error)
      assert.is_false(libgit2.initialized)
      assert.is_false(libgit2.is_enabled())

      vim.fn.delete(path)
    end)

    it('should return an error when the configured path is missing', function()
      libgit2_setting:set('enabled', true)
      local missing = vim.fn.tempname() .. '/missing.dylib'

      local result, err = libgit2.register_module(missing)

      eq(result, nil)
      eq({ 'libgit2 library not found at: ' .. missing }, err)
      eq(err[1], libgit2.load_error)
      assert.is_false(libgit2.initialized)
      assert.is_false(libgit2.is_enabled())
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
    local function set_version(major, minor, rev)
      return {
        git_libgit2_version = function(major_ptr, minor_ptr, rev_ptr)
          major_ptr[0], minor_ptr[0], rev_ptr[0] = major, minor, rev
        end,
      }
    end

    it('accepts libgit2 1.x versions', function()
      local cli = libgit2.cli
      libgit2.cli = set_version(1, 9, 8)
      local ok, version = libgit2._verify_version()
      assert.is_true(ok)
      eq('1.9.8', version)

      libgit2.cli = set_version(1, 7, 2)
      ok, version = libgit2._verify_version()
      libgit2.cli = cli

      assert.is_true(ok)
      eq('1.7.2', version)
    end)

    it('rejects libgit2 versions with a different major version', function()
      local cli = libgit2.cli
      libgit2.cli = set_version(0, 28, 0)

      local result, err = libgit2._verify_version()
      libgit2.cli = cli

      eq(result, nil)
      assert.is_truthy(err:match('expected libgit2 1%.x, found 0%.28%.0'))
    end)
  end)
end)
