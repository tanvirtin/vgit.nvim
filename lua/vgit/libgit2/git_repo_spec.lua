local libgit2 = require('vgit.libgit2')
local libgit2_setting = require('vgit.settings.libgit2')
local libgit2_helper = require('tests.helpers.libgit2')
local test_repo = require('tests.helpers.test_repo')
test_repo.use_driver('raw')
local async = require('tests.helpers.async')({ it = it, before_each = before_each, after_each = after_each })

local eq = assert.are.same
local it = async.it
local before_each = async.before_each
local after_each = async.after_each

local library_path = libgit2_helper.library_path()

if library_path then
  local git_repo = require('vgit.git.git_repo')
  local git_conflict = require('vgit.git.git_conflict')
  require('vgit.libgit2.git_repo')
  require('vgit.libgit2.git_conflict')

  describe('libgit2 git_repo:', function()
    local repo
    local enabled = libgit2_setting:get('enabled')
    local path = libgit2_setting:get('path')

    before_each(function()
      libgit2_setting:set('enabled', true)
      libgit2_setting:set('path', '')
      local ok, err = libgit2.register_module(library_path)
      assert.is_true(ok, vim.inspect(err))

      local create_err
      repo, create_err = test_repo.create_repo({
        initial_commit = true,
        files = {
          ['file1.txt'] = { 'line 1', 'line 2' },
          ['file2.txt'] = { 'content' },
        },
      })
      assert(not create_err, 'Failed to create test repo: ' .. tostring(create_err))
    end)

    after_each(function()
      if repo then test_repo.cleanup(repo) end
      if libgit2.initialized then libgit2.shutdown() end
      libgit2_setting:set('enabled', enabled)
      libgit2_setting:set('path', path)
    end)

    describe('discover()', function()
      it('discovers a repository from its directory and files', function()
        local reponame, err = git_repo.discover(repo)
        assert(not err)
        eq(repo, reponame)

        reponame, err = git_repo.discover(repo .. '/file1.txt')
        assert(not err)
        eq(repo, reponame)
      end)

      it('returns the git directory without a trailing slash', function()
        local git_dir, err = git_repo.discover(repo, { git_dirname = true })
        assert(not err)
        eq(repo .. '/.git', git_dir)
      end)

      it('errors outside a repository', function()
        local reponame, err = git_repo.discover('/nonexistent/path/that/does/not/exist')
        assert(err)
        assert.is_nil(reponame)
      end)
    end)

    describe('exists()', function()
      it('finds repositories from directories and files', function()
        eq(true, git_repo.exists(repo))
        eq(true, git_repo.exists(repo .. '/file1.txt'))
        eq(false, git_repo.exists('/nonexistent/path/that/does/not/exist'))
      end)
    end)

    describe('has()', function()
      it('distinguishes index entries from commit entries', function()
        test_repo.write_file(repo .. '/added.txt', { 'new' })
        test_repo.stage(repo, 'added.txt')

        local in_head, head_err = git_repo.has(repo, 'added.txt', 'HEAD')
        local in_index, index_err = git_repo.has(repo, 'added.txt', 'index')

        assert(not head_err)
        assert(not index_err)
        eq(false, in_head)
        eq(true, in_index)
      end)

      it('checks the requested commit', function()
        local first_commit = test_repo.get_head_commit(repo)
        vim.fn.delete(repo .. '/file1.txt')
        test_repo.create_commit(repo, { message = 'Remove file1' })

        local has_first, first_err = git_repo.has(repo, 'file1.txt', first_commit)
        local has_head, head_err = git_repo.has(repo, 'file1.txt', 'HEAD')

        assert(not first_err)
        assert(not head_err)
        eq(true, has_first)
        eq(false, has_head)
      end)

      it('returns false for untracked and nonexistent files', function()
        test_repo.write_file(repo .. '/untracked.txt', { 'content' })
        eq(false, git_repo.has(repo, 'untracked.txt', 'HEAD'))
        eq(false, git_repo.has(repo, 'nonexistent.txt', 'HEAD'))
      end)
    end)

    describe('ignores()', function()
      it('detects ignored and tracked files', function()
        test_repo.write_file(repo .. '/.gitignore', { '*.log' })
        test_repo.write_file(repo .. '/test.log', { 'log content' })

        eq(true, git_repo.ignores(repo, 'test.log'))
        eq(false, git_repo.ignores(repo, 'file1.txt'))
      end)
    end)

    describe('has_conflict()', function()
      it('detects conflicted files', function()
        local ok, conflict_err = test_repo.create_conflict(repo)
        assert(ok, vim.inspect(conflict_err))

        eq(true, git_conflict.has_conflict(repo, 'conflict.txt'))
        eq(false, git_conflict.has_conflict(repo, 'file1.txt'))
      end)
    end)
  end)
end
