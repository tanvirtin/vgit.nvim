local libgit2 = require('vgit.libgit2')
local libgit2_setting = require('vgit.settings.libgit2')
local libgit2_helper = require('tests.helpers.libgit2')
local test_repo = require('tests.helpers.test_repo')
local utils = require('tests.helpers.utils')
test_repo.use_driver('raw')
local async = require('tests.helpers.async')({ it = it, before_each = before_each, after_each = after_each })

local eq = assert.are.same
local it = async.it
local before_each = async.before_each
local after_each = async.after_each

local library_path = libgit2_helper.library_path()

local function write_raw(path, content)
  local file = assert(io.open(path, 'wb'))
  file:write(content)
  file:close()
end

local function snapshot_entries(entries)
  local snapshot = {}
  for i, entry in ipairs(entries or {}) do
    if entry.type == 'file_header' then
      snapshot[i] = {
        type = 'file_header',
        filename = entry.filename,
        filetype = entry.filetype,
      }
    else
      local hunk = entry.hunk
      snapshot[i] = {
        type = 'hunk',
        filename = entry.filename,
        filetype = entry.filetype,
        header = hunk.header,
        top = hunk.top,
        bot = hunk.bot,
        hunk_type = hunk.type,
        diff = hunk.diff,
        added = hunk.stat.added,
        removed = hunk.stat.removed,
      }
    end
  end
  return snapshot
end

local function snapshot_hunks(hunks)
  local snapshot = {}
  for i, hunk in ipairs(hunks or {}) do
    snapshot[i] = {
      header = hunk.header,
      top = hunk.top,
      bot = hunk.bot,
      hunk_type = hunk.type,
      diff = hunk.diff,
      added = hunk.stat.added,
      removed = hunk.stat.removed,
    }
  end
  return snapshot
end

local function find_file_snapshot(snapshot, filename)
  for _, item in ipairs(snapshot) do
    if item.type == 'file_header' and item.filename == filename then return item end
  end
end

local function file_hunks(snapshot, filename)
  local hunks = {}
  for _, item in ipairs(snapshot) do
    if item.type == 'hunk' and item.filename == filename then hunks[#hunks + 1] = item end
  end
  return hunks
end

if library_path then
  local git_diff = require('vgit.git.git_diff')
  local git_hunks = require('vgit.git.git_hunks')
  local git_setting = require('vgit.settings.git')
  require('vgit.libgit2.git_diff')
  require('vgit.libgit2.git_hunks')

  describe('libgit2 diff:', function()
    local repo
    local enabled = libgit2_setting:get('enabled')
    local path = libgit2_setting:get('path')
    local algorithm = git_setting:get('algorithm')

    local function with_native(fn)
      libgit2_setting:set('enabled', true)
      local result, err = fn()
      libgit2_setting:set('enabled', false)
      local cli_result, cli_err = fn()
      libgit2_setting:set('enabled', true)
      return result, err, cli_result, cli_err
    end

    before_each(function()
      libgit2_setting:set('enabled', true)
      libgit2_setting:set('path', '')
      git_setting:set('algorithm', 'myers')

      local ok, err = libgit2.register_module(library_path)
      assert.is_true(ok, vim.inspect(err))

      local create_err
      repo, create_err = test_repo.create_repo({
        initial_commit = false,
        files = {
          ['alpha.txt'] = {
            'l1',
            'l2',
            'l3',
            'l4',
            'l5',
            'l6',
            'l7',
            'l8',
            'l9',
            'l10',
            'l11',
            'l12',
            'l13',
            'l14',
            'l15',
            'l16',
            'l17',
            'l18',
            'l19',
            'l20',
          },
          ['rename.txt'] = { 'r1', 'r2', 'r3' },
          ['pure.txt'] = { 'p1', 'p2', 'p3' },
          ['mode.sh'] = { '#!/bin/sh', 'echo hi' },
          ['gone.txt'] = { 'goodbye' },
        },
      })
      assert(not create_err, 'Failed to create test repo: ' .. tostring(create_err))

      write_raw(repo .. '/bin.dat', '\0\1\2binary\n')
      write_raw(repo .. '/nonl.txt', 'a\nb')

      local committed, commit_err = test_repo.create_commit(repo, { message = 'initial' })
      assert(committed, vim.inspect(commit_err))

      test_repo.write_file(repo .. '/alpha.txt', {
        'l1',
        'X2',
        'l3',
        'l4',
        'l5',
        'l6',
        'l7',
        'l8',
        'l9',
        'l10',
        'l11',
        'l12',
        'l13',
        'l14',
        'l15',
        'l16',
        'l17',
        'X18',
        'l19',
        'l20',
      })

      local _, mv_err = utils.git_exec({ 'git', '-C', repo, 'mv', 'rename.txt', 'renamed.txt' }, { check = true })
      assert(not mv_err, vim.inspect(mv_err))
      test_repo.write_file(repo .. '/renamed.txt', { 'r1', 'R2', 'r3' })

      _, mv_err = utils.git_exec({ 'git', '-C', repo, 'mv', 'pure.txt', 'pure2.txt' }, { check = true })
      assert(not mv_err, vim.inspect(mv_err))

      utils.git_exec({ 'chmod', '+x', repo .. '/mode.sh' }, { check = true })
      write_raw(repo .. '/bin.dat', '\0\1\3binary\n')
      write_raw(repo .. '/nonl.txt', 'a\nc')
      test_repo.write_file(repo .. '/new.txt', { 'new file' })
      vim.fn.delete(repo .. '/gone.txt')

      committed, commit_err = test_repo.create_commit(repo, { message = 'second' })
      assert(committed, vim.inspect(commit_err))

      test_repo.write_file(repo .. '/alpha.txt', {
        'l1',
        'X2',
        'l3',
        'l4',
        'l5',
        'l6',
        'l7',
        'l8',
        'l9',
        'l10',
        'l11',
        'l12',
        'l13',
        'l14',
        'l15',
        'l16',
        'l17',
        'X18',
        'l19',
        'l20',
        'staged',
      })
      local staged, stage_err = test_repo.stage(repo, 'alpha.txt')
      assert(staged, vim.inspect(stage_err))

      test_repo.write_file(repo .. '/alpha.txt', {
        'l1',
        'X2',
        'l3',
        'l4',
        'l5',
        'l6',
        'l7',
        'l8',
        'l9',
        'l10',
        'l11',
        'l12',
        'l13',
        'l14',
        'l15',
        'l16',
        'l17',
        'X18',
        'l19',
        'l20',
        'staged',
        'unstaged',
      })
      test_repo.write_file(repo .. '/new.txt', { 'new file changed' })
    end)

    after_each(function()
      if repo then test_repo.cleanup(repo) end
      if libgit2.initialized then libgit2.shutdown() end
      libgit2_setting:set('enabled', enabled)
      libgit2_setting:set('path', path)
      git_setting:set('algorithm', algorithm)
    end)

    it('matches CLI range diff entries for commits with multiple hunks and renames', function()
      local result, err, cli_result, cli_err = with_native(function()
        return git_diff.range_hunk_entries(repo, 'HEAD~1', 'HEAD')
      end)

      assert.is_nil(err)
      assert.is_nil(cli_err)
      eq(snapshot_entries(cli_result), snapshot_entries(result))

      local snapshot = snapshot_entries(result)
      local alpha_hunks = file_hunks(snapshot, 'alpha.txt')
      eq(2, #alpha_hunks)
      eq({ ' l1', '-l2', '+X2', ' l3', ' l4', ' l5' }, alpha_hunks[1].diff)
      eq({ ' l15', ' l16', ' l17', '-l18', '+X18', ' l19', ' l20' }, alpha_hunks[2].diff)

      local rename_header = find_file_snapshot(snapshot, 'rename.txt -> renamed.txt')
      assert.is_not_nil(rename_header)
      eq('text', rename_header.filetype)

      assert.is_not_nil(find_file_snapshot(snapshot, 'new.txt'))
      assert.is_nil(find_file_snapshot(snapshot, 'pure.txt'))
      assert.is_nil(find_file_snapshot(snapshot, 'pure2.txt'))
      assert.is_nil(find_file_snapshot(snapshot, 'bin.dat'))
      assert.is_nil(find_file_snapshot(snapshot, 'mode.sh'))

      local gone_hunks = file_hunks(snapshot, 'gone.txt')
      eq(1, #gone_hunks)
      eq({ '-goodbye' }, gone_hunks[1].diff)
    end)

    it('matches CLI staged diffs before the first commit', function()
      test_repo.cleanup(repo)
      repo = assert(test_repo.create_repo({ initial_commit = false, files = { ['first.txt'] = { 'first' } } }))
      assert(test_repo.stage(repo, 'first.txt'))
      local entries, err, expected, cli_err = with_native(function()
        return git_diff.staged_hunk_entries(repo)
      end)
      assert.is_nil(err)
      assert.is_nil(cli_err)
      assert.is_true(#entries > 0)
      eq(snapshot_entries(expected), snapshot_entries(entries))

      local hunks, hunk_err, cli_hunks, cli_hunk_err = with_native(function()
        return git_hunks.list(repo, { staged = true, filename = 'first.txt' })
      end)
      assert.is_nil(hunk_err)
      assert.is_nil(cli_hunk_err)
      eq(snapshot_hunks(cli_hunks), snapshot_hunks(hunks))
    end)

    it('can repeatedly read patches without exhausting LuaJIT callback slots', function()
      for _ = 1, 400 do
        local hunks, err = git_hunks.list(repo, { staged = true, filename = 'alpha.txt' })
        assert.is_nil(err)
        assert.is_true(#hunks > 0)
      end
    end)

    it('matches CLI staged and unstaged diff entries', function()
      local result, err, cli_result, cli_err = with_native(function()
        return git_diff.staged_hunk_entries(repo)
      end)

      assert.is_nil(err)
      assert.is_nil(cli_err)
      eq(snapshot_entries(cli_result), snapshot_entries(result))

      local snapshot = snapshot_entries(result)
      assert.is_not_nil(find_file_snapshot(snapshot, 'alpha.txt'))
      assert.is_nil(find_file_snapshot(snapshot, 'new.txt'))
      local hunks = file_hunks(snapshot, 'alpha.txt')
      eq(1, #hunks)
      eq({ '+staged' }, { hunks[1].diff[#hunks[1].diff] })

      result, err, cli_result, cli_err = with_native(function()
        return git_diff.unstaged_hunk_entries(repo)
      end)

      assert.is_nil(err)
      assert.is_nil(cli_err)
      eq(snapshot_entries(cli_result), snapshot_entries(result))

      snapshot = snapshot_entries(result)
      assert.is_not_nil(find_file_snapshot(snapshot, 'alpha.txt'))
      assert.is_not_nil(find_file_snapshot(snapshot, 'new.txt'))
      hunks = file_hunks(snapshot, 'alpha.txt')
      eq(1, #hunks)
      local last = hunks[1].diff[#hunks[1].diff]
      eq('+unstaged', last)
    end)

    it('matches CLI single-file hunks for staged, unstaged, range, worktree and root diffs', function()
      local cases = {
        { staged = true, filename = 'alpha.txt' },
        { staged = false, filename = 'alpha.txt' },
        { parent = 'HEAD~1', current = 'HEAD', filename = 'alpha.txt' },
        { parent = 'HEAD~1', current = 'HEAD', filename = 'nonl.txt' },
        { parent = 'HEAD~1', current = 'HEAD', filename = 'renamed.txt' },
        { parent = 'HEAD~1', current = 'HEAD', filename = 'pure2.txt' },
        { parent = 'HEAD~1', current = 'HEAD', filename = 'bin.dat' },
        { parent = 'HEAD~1', current = 'HEAD', filename = 'mode.sh' },
        { parent = 'HEAD', filename = 'alpha.txt' },
        { parent = '', current = 'HEAD', filename = 'new.txt' },
      }

      for _, opts in ipairs(cases) do
        local result, err, cli_result, cli_err = with_native(function()
          return git_hunks.list(repo, opts)
        end)
        assert.is_nil(err, vim.inspect(err))
        assert.is_nil(cli_err, vim.inspect(cli_err))
        eq(snapshot_hunks(cli_result), snapshot_hunks(result))
      end

      local root_result, root_err = git_hunks.list(repo, { parent = '', current = 'HEAD', filename = 'new.txt' })
      assert.is_nil(root_err)
      eq(1, #root_result)
      eq({ '+new file' }, root_result[1].diff)
    end)

    it('returns empty hunks for binary and mode-only changes', function()
      local binary_result, binary_err =
        git_hunks.list(repo, { parent = 'HEAD~1', current = 'HEAD', filename = 'bin.dat' })
      local mode_result, mode_err = git_hunks.list(repo, { parent = 'HEAD~1', current = 'HEAD', filename = 'mode.sh' })

      assert.is_nil(binary_err)
      assert.is_nil(mode_err)
      eq({}, binary_result)
      eq({}, mode_result)
    end)

    it('keeps cached repository handles in sync with working tree and commit changes', function()
      local before = git_diff.unstaged_hunk_entries(repo)
      assert.is_not_nil(before)
      local before_snapshot = snapshot_entries(before)
      assert.is_not_nil(find_file_snapshot(before_snapshot, 'new.txt'))

      test_repo.write_file(repo .. '/new.txt', { 'new file changed again' })
      local after = git_diff.unstaged_hunk_entries(repo)
      assert.is_not_nil(after)
      local after_snapshot = snapshot_entries(after)
      local new_hunks = file_hunks(after_snapshot, 'new.txt')
      eq(1, #new_hunks)
      eq({ '-new file', '+new file changed again' }, new_hunks[1].diff)

      local committed, commit_err =
        test_repo.create_commit(repo, { files = { ['alpha.txt'] = { 'committed change' } }, message = 'third' })
      assert(committed, vim.inspect(commit_err))

      local range_result, range_err = git_diff.range_hunk_entries(repo, 'HEAD~1', 'HEAD')
      assert.is_nil(range_err)
      local snapshot = snapshot_entries(range_result)
      assert.is_not_nil(find_file_snapshot(snapshot, 'alpha.txt'))
      local alpha_hunks = file_hunks(snapshot, 'alpha.txt')
      eq(1, #alpha_hunks)
      local found_added = false
      for _, line in ipairs(alpha_hunks[1].diff) do
        if line == '+committed change' then found_added = true end
      end
      assert.is_true(found_added)
    end)

    it('falls back to CLI when libgit2 is disabled or the algorithm is unsupported', function()
      libgit2_setting:set('enabled', false)
      local cli_result, cli_err = git_diff.range_hunk_entries(repo, 'HEAD~1', 'HEAD')
      assert.is_nil(cli_err)
      assert.is_table(cli_result)
      assert.is_not_nil(find_file_snapshot(snapshot_entries(cli_result), 'alpha.txt'))

      libgit2_setting:set('enabled', true)
      git_setting:set('algorithm', 'histogram')
      local fallback_result, fallback_err, expected_result, expected_err = with_native(function()
        return git_diff.range_hunk_entries(repo, 'HEAD~1', 'HEAD')
      end)
      assert.is_nil(fallback_err)
      assert.is_nil(expected_err)
      eq(snapshot_entries(expected_result), snapshot_entries(fallback_result))
    end)

    it('preserves argument validation errors and returns errors for invalid refs', function()
      local result, err = git_hunks.list(nil)
      assert.is_nil(result)
      eq({ 'reponame is required' }, err)

      result, err = git_hunks.list(repo, { filenames = { 'one.txt' } })
      assert.is_nil(result)
      eq({ 'incorrect number of files provided' }, err)

      result, err = git_diff.range_hunk_entries(repo, 'does-not-exist', 'HEAD')
      assert.is_nil(result)
      assert.is_table(err)

      result, err = git_hunks.list(repo, { parent = 'does-not-exist', current = 'HEAD', filename = 'alpha.txt' })
      assert.is_nil(result)
      assert.is_table(err)
    end)
  end)
end
