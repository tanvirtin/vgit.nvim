local scenario = require('tests.scenario')({ it = it })

describe('scenario: blame and history', function()
  scenario.flow('range history skips unrelated edits', {
    files = { ['file.txt'] = { 'one', 'two' } },
    history = {
      { message = 'selected edit', files = { ['file.txt'] = { 'one', 'TWO' } } },
      { message = 'unrelated edit', files = { ['file.txt'] = { 'ONE', 'TWO' } } },
    },
    steps = {
      { cd = '$repo' },
      { edit = 'file.txt' },
      { cmd = '2,2VGit log' },
      { await_text = 'selected edit' },
    },
    assert = function(ctx)
      assert.is_nil(ctx.observe.frame(ctx):find('unrelated edit', 1, true))
    end,
  })

  scenario.flow('range blame shows only selected lines', {
    files = { ['file.txt'] = { 'outside_selection', 'earlier_text' } },
    history = { { message = 'inside edit', files = { ['file.txt'] = { 'outside_selection', 'inside_selection' } } } },
    steps = {
      { cd = '$repo' },
      { edit = 'file.txt' },
      { cmd = '2,2VGit blame' },
      { await_text = 'inside edit' },
      { snap = 'selected' },
      { keys = '<CR>' },
      { await_text = 'earlier_text' },
      { keys = '<BS>' },
      { await_text = 'inside edit' },
      { snap = 'restored' },
    },
    expect = { screen_has = { 'inside_selection', 'inside edit' }, screen_same = { 'selected', 'restored' } },
    assert = function(ctx)
      assert.is_nil(ctx.observe.frame(ctx):find('outside_selection', 1, true))
    end,
  })

  scenario.test('the blame lens stays inside a right split with winborder set', function(s)
    local main = s.world:repo('main', { ['file.txt'] = { 'one', 'two' } })
    s.editor:cmd('cd ' .. main)
    if vim.fn.exists('+winborder') == 1 then s.editor:cmd('set winborder=bold') end
    s.editor:cmd('botright vsplit file.txt')
    s.editor:cmd('VGit blame')
    s.editor:await_text('initial')
    local bounds = s.editor.terminal:rpc_eval_json([[(function()
      local result = {}
      for _, id in ipairs(vim.api.nvim_list_wins()) do
        local cfg = vim.api.nvim_win_get_config(id)
        if cfg.relative ~= '' then
          table.insert(result, {cfg.col, cfg.width, vim.o.columns})
        end
      end
      return result
    end)()]])
    assert.is_true(#bounds > 0)
    for _, win in ipairs(bounds) do
      assert.is_true(win[1] >= math.floor(win[3] / 2))
      assert.is_true(win[1] + win[2] <= win[3])
    end
  end)

  scenario.flow('blame view shows the commit that last touched the line', {
    files = { ['file.txt'] = { 'one', 'two' } },
    history = { { message = 'touch line two', files = { ['file.txt'] = { 'one', 'TWO' } } } },
    steps = {
      { cd = '$repo' },
      { edit = 'file.txt' },
      { cursor = { 2, 1 } },
      { cmd = 'VGit blame' },
      { await_text = 'touch line two' },
    },
    expect = {
      screen_has = { 'touch line two', 'Scenario' },
    },
  })

  scenario.flow('log view lists history newest first', {
    files = { ['file.txt'] = { 'one' } },
    history = {
      { message = 'second', files = { ['file.txt'] = { 'two' } } },
      { message = 'third', files = { ['file.txt'] = { 'three' } } },
    },
    steps = { { open = 'log' }, { await_text = 'third' } },
    expect = { screen_has = { 'third', 'second', 'initial' } },
    assert = function(ctx)
      local frame = ctx.observe.frame(ctx)
      assert.is_true(frame:find('third', 1, true) < frame:find('second', 1, true))
      assert.is_true(frame:find('second', 1, true) < frame:find('initial', 1, true))
    end,
  })
end)

describe('scenario: project diff', function()
  scenario.flow('project diff marks the selected change with scrolloff', {
    files = { ['a.txt'] = { 'line one', 'before', 'line three' } },
    changes = { ['a.txt'] = { 'line one', 'after', 'line three' } },
    steps = {
      { cd = '$repo' },
      { cmd = vim.fn.exists('+winborder') == 1 and 'set scrolloff=5 winborder=bold' or 'set scrolloff=5' },
      { cmd = 'VGit diff' },
      { await_text = 'after' },
      { keys = '<C-j>' },
      { settle = 400 },
    },
    assert = function(ctx)
      local frame = ctx.observe.frame(ctx)
      assert.is_truthy(frame:match('>[^\n]*before') or frame:match('>[^\n]*after'), frame)
    end,
  })

  scenario.flow('project diff lists every changed file', {
    files = { ['a.txt'] = { 'a' }, ['b.txt'] = { 'b' } },
    changes = { ['a.txt'] = { 'a2' }, ['b.txt'] = { 'b2' } },
    steps = {
      { cd = '$repo' },
      { cmd = 'VGit diff' },
      {
        await_text = 'a2',
      },
    },
    expect = { screen_has = { 'a.txt', 'b.txt', 'a2', 'b2' } },
  })
end)
