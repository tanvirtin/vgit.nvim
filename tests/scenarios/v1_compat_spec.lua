local scenario = require('tests.scenario')({ it = it })
local World = require('tests.scenario.world')

describe('scenario: v1 configs keep working', function()
  scenario.flow('a v1 keymap naming buffer_blame_preview opens the blame lens', {
    files = { ['file.txt'] = { 'one', 'two' } },
    history = { { message = 'touch line two', files = { ['file.txt'] = { 'one', 'TWO' } } } },
    config = { keymaps = { ['n <leader>gb'] = 'buffer_blame_preview' } },
    steps = {
      { cd = '$repo' },
      { edit = 'file.txt' },
      { cursor = { 2, 1 } },
      { keys = '<leader>gb' },
      { dismiss = true },
      { await_text = 'touch line two' },
    },
    expect = {
      screen_has = { 'touch line two' },
      messages_has = { 'buffer_blame_preview is deprecated', ':VGit blame' },
    },
  })

  scenario.flow('buffer_history_preview lists only the commits that touched the file', {
    files = { ['a.txt'] = { 'a' }, ['b.txt'] = { 'b' } },
    history = {
      { message = 'change a', files = { ['a.txt'] = { 'a2' } } },
      { message = 'change b', files = { ['b.txt'] = { 'b2' } } },
    },
    steps = {
      { cd = '$repo' },
      { edit = 'a.txt' },
      { cmd = 'VGit buffer_history_preview' },
      { dismiss = true },
      { await_text = 'initial: a.txt' },
    },
    expect = {
      screen_has = { 'change a: a.txt', 'initial: a.txt', 'a2' },
      screen_hasnt = { 'change b', 'Unknown command' },
    },
  })

  scenario.flow('v1 project_diff_preview keymaps drive the status view', {
    files = { ['file.txt'] = { 'base' } },
    changes = { ['file.txt'] = { 'changed' } },
    config = {
      settings = {
        project_diff_preview = { keymaps = { buffer_stage = { key = 'a', desc = 'Stage' } } },
      },
    },
    steps = {
      { dismiss = true },
      { open = 'status' },
      { keys = 'a' },
    },
    expect = {
      git_status = 'M  file.txt',
      messages_has = { 'settings.project_diff_preview is deprecated', 'settings.status_diff_view' },
    },
  })
end)

describe('scenario: v1 feature parity', function()
  for _, preview in ipairs({
    { log = 'project_logs_preview', stash = 'project_stash_preview', setting = 'project_logs_preview' },
    { log = 'log --preview', stash = 'stash --preview', setting = 'commit_picker' },
  }) do
    scenario.flow(preview.log .. ' pages through more than 100 commits without entering search', {
      files = { ['a.txt'] = { 'one' } },
      config = { settings = { [preview.setting] = { keymaps = { next = 'L', previous = 'H' } } } },
      arrange = function(ctx)
        for i = 1, 100 do
          ctx.world:git(ctx.repo, 'commit', '-q', '--allow-empty', '-m', 'revision ' .. i)
        end
      end,
      steps = {
        { cd = '$repo' },
        { dismiss = true },
        { cmd = 'VGit ' .. preview.log },
        { dismiss = true },
        { await_text = 'revision 100' },
        { keys = 'L' },
        { await_text = 'initial' },
        { keys = 'H' },
        { await_text = 'revision 100' },
      },
      expect = { screen_has = { 'revision 100' } },
    })

    scenario.flow(preview.stash .. ' accepts normal-mode actions immediately', {
      files = { ['f.txt'] = { 'base' } },
      changes = { ['f.txt'] = { 'stashed' } },
      stashes = { 'saved change' },
      steps = {
        { cd = '$repo' },
        { cmd = 'VGit ' .. preview.stash },
        { dismiss = true },
        { await_text = 'saved change' },
        { keys = 'p' },
      },
      expect = { file = { ['f.txt'] = { 'stashed' } } },
    })
  end

  scenario.flow('the log picker opens every commit marked with Tab', {
    files = { ['a.txt'] = { 'a' }, ['b.txt'] = { 'b' } },
    history = {
      { message = 'change a', files = { ['a.txt'] = { 'a2' } } },
      { message = 'change b', files = { ['b.txt'] = { 'b2' } } },
    },
    steps = {
      { open = 'log' },
      { await_text = 'change b' },
      { keys = '<Tab>' },
      { keys = '<Tab>' },
      { keys = '<CR>' },
      { await_text = 'change a: a.txt' },
    },
    expect = {
      screen_has = { 'change b: b.txt', 'change a: a.txt', 'a2', 'b2' },
      screen_hasnt = { 'initial: ' },
    },
  })

  scenario.flow(':VGit show with several commits and a file shows that file in each', {
    files = { ['a.txt'] = { 'a' }, ['b.txt'] = { 'b' } },
    history = {
      { message = 'first', files = { ['a.txt'] = { 'a2' }, ['b.txt'] = { 'b2' } } },
      { message = 'second', files = { ['a.txt'] = { 'a3' }, ['b.txt'] = { 'b3' } } },
    },
    steps = {
      { cd = '$repo' },
      { cmd = 'VGit show HEAD HEAD~1 -- a.txt' },
      { await_text = 'first: a.txt' },
    },
    expect = {
      screen_has = { 'second: a.txt', 'first: a.txt', 'a3', 'a2' },
      screen_hasnt = { 'b.txt' },
    },
  })

  scenario.flow('S saves a commit only in normal mode', {
    files = { ['f.txt'] = { 'one' } },
    staged = { ['f.txt'] = { 'two' } },
    steps = {
      { cd = '$repo' },
      { cmd = 'VGit project_commit_preview' },
      { dismiss = true },
      { await_text = '<Esc>q to cancel' },
      { keys = 'Save Some Stuff<Esc>S' },
      { settle = 800 },
    },
    expect = { git_status = '', git_log = { 'Save Some Stuff', 'initial' } },
  })

  for _, layout in ipairs({ 'unified', 'split' }) do
    local focus = layout == 'split' and 'Z' or '<Tab>'
    scenario.flow('switch focus and stage from the ' .. layout .. ' diff pane', {
      files = { ['f.txt'] = { 'one' } },
      changes = { ['f.txt'] = { 'two' } },
      config = {
        settings = {
          scene = { diff_preference = layout },
          project_diff_preview = layout == 'split' and { keymaps = { toggle_focus = { key = focus } } } or nil,
        },
      },
      steps = {
        { dismiss = true },
        { open = 'status' },
        { keys = focus },
        { keys = focus },
        { keys = focus },
        {
          run = function(ctx)
            assert.are.equal('1', ctx.editor.terminal:rpc_eval('vim.fn.maparg(\'gs\', \'n\') ~= \'\' and 1 or 0'))
          end,
        },
        { keys = 'S' },
      },
      expect = { git_status = 'M  f.txt' },
    })
  end

  local base = World.numbered_lines(40, 'line')
  local edited = vim.deepcopy(base)
  edited[2] = 'CHANGED 2'
  edited[38] = 'CHANGED 38'

  for _, command in ipairs({ 'project_diff_preview', 'status --preview' }) do
    for _, layout in ipairs({ 'unified', 'split' }) do
      scenario.flow(command .. ' returns to the selected line in ' .. layout, {
        files = { ['f.txt'] = base },
        changes = { ['f.txt'] = edited },
        config = { settings = { scene = { diff_preference = layout } } },
        steps = {
          { cd = '$repo' },
          { cmd = 'VGit ' .. command },
          { dismiss = true },
          { await_text = 'CHANGED 2' },
          { search = 'CHANGED 38' },
          { keys = '<Esc>' },
          {
            wait_until = function(ctx)
              return ctx.editor.terminal:rpc_eval('vim.fn.expand(\'%:t\') .. \':\' .. vim.fn.line(\'.\')') == 'f.txt:38'
            end,
            desc = 'return to line 38 of f.txt',
          },
        },
        assert = function(ctx)
          assert.are.equal('unstaged', ctx.editor.terminal:rpc_eval('vim.b.vgit_last_entry_type'))
        end,
      })
    end
  end

  scenario.flow('the file diff resets the hunk under the cursor with r', {
    files = { ['f.txt'] = base },
    changes = { ['f.txt'] = edited },
    steps = {
      { cd = '$repo' },
      { edit = 'f.txt' },
      { cmd = 'VGit diff --buffer' },
      { await_text = 'CHANGED 2' },
      { search = 'CHANGED 38' },
      { keys = 'r' },
      { keys = 'y<CR>' },
    },
    expect = {
      assert = function(ctx)
        local content = table.concat(vim.fn.readfile(ctx.repo .. '/f.txt'), '\n')
        assert.is_truthy(content:find('CHANGED 2', 1, true), 'untouched hunk must remain')
        assert.is_falsy(content:find('CHANGED 38', 1, true), 'reset hunk must be reverted')
      end,
    },
  })

  scenario.flow('the hunk lens stages the hunk under the cursor with s', {
    files = { ['f.txt'] = base },
    changes = { ['f.txt'] = edited },
    steps = {
      { cd = '$repo' },
      { edit = 'f.txt' },
      { cursor = { 38, 1 } },
      { cmd = 'VGit hunk' },
      { await_text = 'CHANGED 38' },
      { keys = 's' },
    },
    expect = {
      assert = function(ctx)
        local staged = ctx.world:git(ctx.repo, 'diff', '--cached', '--unified=0')
        assert.is_truthy(staged:find('CHANGED 38', 1, true), 'the lens hunk should be staged')
        assert.is_falsy(staged:find('CHANGED 2', 1, true), 'the other hunk must stay unstaged')
      end,
    },
  })

  scenario.flow('the hunk lens shows an edit that is not saved yet', {
    files = { ['f.txt'] = base },
    steps = {
      { cd = '$repo' },
      { edit = 'f.txt' },
      { cursor = { 38, 1 } },
      { keys = 'ccUNSAVED 38<Esc>' },
      { cmd = 'VGit hunk' },
      { await_text = 'line38' },
    },
    expect = { screen_has = { 'UNSAVED 38', 'line38' }, screen_hasnt = { 'No hunks' } },
  })

  scenario.flow('the hunk lens resets the hunk under the cursor in the buffer with r', {
    files = { ['f.txt'] = base },
    changes = { ['f.txt'] = edited },
    steps = {
      { cd = '$repo' },
      { edit = 'f.txt' },
      { cursor = { 38, 1 } },
      { cmd = 'VGit hunk' },
      { await_text = 'CHANGED 38' },
      { keys = 'r' },
    },
    expect = {
      buffer_lines = (function()
        local lines = vim.deepcopy(base)
        lines[2] = 'CHANGED 2'
        return lines
      end)(),
      cursor_line = 38,
    },
  })

  scenario.flow('enter in the blame lens opens the whole commit', {
    files = { ['a.txt'] = { 'one', 'two' }, ['b.txt'] = { 'b' } },
    history = {
      { message = 'touch both', files = { ['a.txt'] = { 'one', 'TWO' }, ['b.txt'] = { 'b2' } } },
    },
    steps = {
      { cd = '$repo' },
      { edit = 'a.txt' },
      { cursor = { 2, 1 } },
      { cmd = 'VGit blame' },
      { await_text = 'touch both' },
      { keys = '<CR>' },
      { await_text = 'b.txt' },
    },
    expect = { screen_has = { 'a.txt', 'b.txt', 'b2' } },
  })

  scenario.flow('J and K move between files from the diff pane of the status view', {
    files = { ['a.txt'] = { 'a' }, ['b.txt'] = { 'b' }, ['c.txt'] = { 'c' } },
    changes = { ['a.txt'] = { 'a2' }, ['b.txt'] = { 'b2' }, ['c.txt'] = { 'c2' } },
    steps = {
      { open = 'status' },
      { focus = { mapped = 'gs' } },
      { await_text = 'a2' },
      { keys = 'J' },
      { expect = { screen_has = { 'b2' }, screen_hasnt = { 'a2' } } },
      { keys = 'J' },
      { expect = { screen_has = { 'c2' }, screen_hasnt = { 'b2' } } },
      { keys = 'K' },
      { expect = { screen_has = { 'b2' }, screen_hasnt = { 'c2' } } },
    },
  })

  local nested = { ['dir/sub/f.txt'] = { 'one' }, ['top.txt'] = { 'top' } }

  scenario.flow('the status view stages a file while the cwd is a subdirectory', {
    files = nested,
    changes = { ['dir/sub/f.txt'] = { 'two' } },
    steps = {
      { cd = '$repo/dir' },
      { cmd = 'VGit status' },
      { await_text = 'Changes' },
      { focus = { mapped = 'gs' } },
      { keys = 's' },
    },
    expect = { git_status = 'M  dir/sub/f.txt' },
  })

  scenario.flow('the status view stages a hunk while the cwd is a subdirectory', {
    files = nested,
    changes = { ['dir/sub/f.txt'] = { 'two' } },
    steps = {
      { cd = '$repo/dir' },
      { cmd = 'VGit status' },
      { await_text = 'Changes' },
      { focus = { mapped = 'gs' } },
      { search = 'two' },
      { keys = 'gs' },
    },
    expect = { git_status = 'M  dir/sub/f.txt' },
  })

  scenario.flow('the file diff stages the buffer while the cwd is a subdirectory', {
    files = nested,
    changes = { ['dir/sub/f.txt'] = { 'two' } },
    steps = {
      { cd = '$repo/dir' },
      { edit = 'sub/f.txt' },
      { cmd = 'VGit diff --buffer' },
      { await_text = 'two' },
      { keys = 'S' },
    },
    expect = { git_status = 'M  dir/sub/f.txt' },
  })

  scenario.flow('the hunk lens and buffer keymap stage while the cwd is a subdirectory', {
    files = { ['dir/sub/f.txt'] = { 'one' }, ['dir/sub/g.txt'] = { 'g' } },
    changes = { ['dir/sub/f.txt'] = { 'two' }, ['dir/sub/g.txt'] = { 'g2' } },
    config = { keymaps = { ['n <leader>hs'] = 'buffer_hunk_stage' } },
    steps = {
      { cd = '$repo/dir/sub' },
      { edit = 'f.txt' },
      { cmd = 'VGit hunk' },
      { await_text = 'two' },
      { keys = 's' },
      { edit = 'g.txt' },
      { keys = '<leader>hs' },
    },
    expect = { git_status = 'M  dir/sub/f.txt\nM  dir/sub/g.txt' },
  })
end)
