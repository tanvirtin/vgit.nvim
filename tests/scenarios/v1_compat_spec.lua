local scenario = require('tests.scenario')({ it = it })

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
end)
