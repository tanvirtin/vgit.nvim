local event = require('vgit.core.event')
local display_service = require('vgit.ui.display_service')

local eq = assert.are.same

describe('display_service:', function()
  before_each(function()
    display_service.reset()
  end)

  after_each(function()
    display_service.reset()
  end)

  describe('get_active_view', function()
    it('should return nil when no view is active', function()
      assert.is_nil(display_service.get_active_view())
    end)
  end)

  describe('register_events', function()
    it('should be idempotent — calling twice does not double-register handlers', function()
      display_service.register_events()
      display_service.register_events()

      local ok = pcall(event.emit, 'VGitDirChanged', {})
      assert.is_true(ok)
      assert.is_nil(display_service.get_active_view())
    end)
  end)

  describe('reset', function()
    it('should clear active_view', function()
      display_service.reset()
      assert.is_nil(display_service.get_active_view())
    end)

    it('should allow re-registering events after reset', function()
      display_service.register_events()
      display_service.reset()

      assert.has_no.errors(function()
        display_service.register_events()
      end)
    end)
  end)

  describe('toggle_diff_preference', function()
    it('should not error when toggled', function()
      assert.has_no.errors(function()
        display_service.toggle_diff_preference()
      end)
    end)
  end)

  describe('help', function()
    it('should return false when no active view', function()
      assert.is_false(display_service.help())
    end)
  end)

  describe('VGitDirChanged handler', function()
    it('should not error when no active view is open', function()
      display_service.register_events()

      local ok = pcall(event.emit, 'VGitDirChanged', {})

      assert.is_true(ok)
    end)

    it('should leave active_view nil after firing with no open view', function()
      display_service.register_events()

      event.emit('VGitDirChanged', {})

      assert.is_nil(display_service.get_active_view())
    end)

    it('should not clear _events_registered (unlike reset)', function()
      display_service.register_events()

      local ok = pcall(function()
        event.emit('VGitDirChanged', {})
        event.emit('VGitDirChanged', {})
      end)

      assert.is_true(ok)
      assert.is_nil(display_service.get_active_view())
    end)
  end)

  describe('working tree refresh', function()
    local function count_autocmds(name)
      return #vim.api.nvim_get_autocmds({ event = name })
    end

    it('should register FocusGained and BufWritePost handlers', function()
      local focus_before = count_autocmds('FocusGained')
      local write_before = count_autocmds('BufWritePost')

      display_service.register_events()

      eq(focus_before + 1, count_autocmds('FocusGained'))
      eq(write_before + 1, count_autocmds('BufWritePost'))
    end)

    it('should remove the handlers on reset', function()
      local focus_before = count_autocmds('FocusGained')

      display_service.register_events()
      display_service.reset()

      eq(focus_before, count_autocmds('FocusGained'))
    end)

    it('should not register the handlers twice', function()
      local focus_before = count_autocmds('FocusGained')

      display_service.register_events()
      display_service.register_events()

      eq(focus_before + 1, count_autocmds('FocusGained'))
    end)

    it('should not error when focus returns with no active view', function()
      display_service.register_events()

      local ok = pcall(vim.api.nvim_exec_autocmds, 'FocusGained', {})

      assert.is_true(ok)
    end)
  end)

  describe('build_commit_section', function()
    local GitCommit = require('vgit.git.GitCommit')

    it('should diff each file against the parent commit', function()
      local commit = GitCommit({ hash = 'abc1234567890', parent_hash = 'def0000000000', message = 'Fix bug\n\nbody' })
      commit.files = { { filename = 'a.lua' } }

      local section = display_service.build_commit_section(commit)

      eq('abc1234 Fix bug', section.title)
      eq(
        { { status = { filename = 'a.lua' }, range = { from = 'def0000000000', to = 'abc1234567890' } } },
        section.entries
      )
    end)

    it('should diff a root commit against the empty tree', function()
      local commit = GitCommit({ hash = 'abc1234567890', message = 'Initial' })
      commit.files = { { filename = 'a.lua' } }

      eq(GitCommit.EMPTY_TREE_HASH, display_service.build_commit_section(commit).entries[1].range.from)
    end)
  end)

  describe('load_commits', function()
    local function make_repo(trees)
      return {
        tree = function(_, ref)
          local tree = trees[ref]
          return {
            commit = function()
              if not tree then return nil, { 'bad revision ' .. ref } end
              return { commit_hash = ref }, nil
            end,
            files = function()
              return tree, nil
            end,
          }
        end,
      }
    end

    it('should load every ref in order with its files', function()
      local repo = make_repo({ one = { { filename = 'a.lua' } }, two = { { filename = 'b.lua' } } })

      local commits, err = display_service.load_commits(repo, { 'one', 'two' })

      assert.is_nil(err)
      eq({ 'one', 'two' }, { commits[1].commit_hash, commits[2].commit_hash })
      eq('b.lua', commits[2].files[1].filename)
    end)

    it('should keep only the wanted files, matching renames by their old name', function()
      local repo = make_repo({
        one = {
          { filename = 'a.lua' },
          { filename = 'b.lua' },
          { filename = 'c.lua', old_filename = 'old.lua' },
        },
      })

      local commits = display_service.load_commits(repo, { 'one' }, { 'b.lua', 'old.lua' })

      eq(
        { 'b.lua', 'c.lua' },
        vim.tbl_map(function(file)
          return file.filename
        end, commits[1].files)
      )
    end)

    it('should report a ref that cannot be read', function()
      local commits, err = display_service.load_commits(make_repo({}), { 'nope' })

      assert.is_nil(commits)
      eq('Failed to get commit info: bad revision nope', err)
    end)
  end)
end)
