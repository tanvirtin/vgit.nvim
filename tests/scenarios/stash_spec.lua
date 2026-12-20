local scenario = require('tests.scenario')({ it = it })

describe('scenario: stash view actions', function()
  scenario.flow('Esc leaves the search so j and a apply the second stash from the keyboard', {
    files = { ['a.txt'] = { 'a' }, ['b.txt'] = { 'b' } },
    arrange = function(ctx)
      ctx.world:write(ctx.repo .. '/a.txt', { 'first edit' })
      ctx.world:git(ctx.repo, 'stash', 'push', '-q', '-m', 'older')
      ctx.world:write(ctx.repo .. '/b.txt', { 'second edit' })
      ctx.world:git(ctx.repo, 'stash', 'push', '-q', '-m', 'newer')
    end,
    steps = {
      { open = 'stash' },
      { await_text = 'older' },
      { keys = '<Esc>' },
      { keys = 'j' },
      { keys = 'a' },
    },
    expect = {
      file = { ['a.txt'] = { 'first edit' }, ['b.txt'] = { 'b' } },
      screen_has = { 'older', 'newer' },
    },
  })

  scenario.flow('pop restores the stashed change and empties the stash list', {
    files = { ['file.txt'] = { 'base' } },
    changes = { ['file.txt'] = { 'stashed edit' } },
    stashes = { 'wip pop' },
    steps = {
      { open = 'stash' },
      { await_text = 'wip pop' },
      { focus = 'diff' },
      { keys = 'p' },
    },
    expect = {
      file = { ['file.txt'] = { 'stashed edit' } },
    },
    assert = function(ctx)
      assert.are.same('', ctx.world:git(ctx.repo, 'stash', 'list'))
    end,
  })

  scenario.flow('apply restores the change but keeps the stash entry', {
    files = { ['file.txt'] = { 'base' } },
    changes = { ['file.txt'] = { 'stashed edit' } },
    stashes = { 'wip apply' },
    steps = {
      { open = 'stash' },
      { await_text = 'wip apply' },
      { focus = 'diff' },
      { keys = 'a' },
    },
    expect = {
      file = { ['file.txt'] = { 'stashed edit' } },
    },
    assert = function(ctx)
      assert.is_truthy(ctx.world:git(ctx.repo, 'stash', 'list'):find('wip apply', 1, true))
    end,
  })

  scenario.flow('drop asks first, and declining keeps the stash', {
    files = { ['file.txt'] = { 'base' } },
    changes = { ['file.txt'] = { 'stashed edit' } },
    stashes = { 'wip drop' },
    steps = {
      { open = 'stash' },
      { await_text = 'wip drop' },
      { focus = 'diff' },
      { keys = 'd' },
      { await_text = 'Drop stash@{0}?' },
      { keys = 'n<CR>' },
    },
    assert = function(ctx)
      assert.is_truthy(ctx.world:git(ctx.repo, 'stash', 'list'):find('wip drop', 1, true))
    end,
  })

  scenario.flow('drop removes the stash when confirmed', {
    files = { ['file.txt'] = { 'base' } },
    changes = { ['file.txt'] = { 'stashed edit' } },
    stashes = { 'wip drop' },
    steps = {
      { open = 'stash' },
      { await_text = 'wip drop' },
      { focus = 'diff' },
      { keys = 'd' },
      { await_text = 'Drop stash@{0}?' },
      { keys = 'y<CR>' },
    },
    assert = function(ctx)
      assert.are.same('', ctx.world:git(ctx.repo, 'stash', 'list'))
    end,
  })

  scenario.flow('clear asks first, and declining keeps the stash', {
    files = { ['file.txt'] = { 'base' } },
    changes = { ['file.txt'] = { 'stashed edit' } },
    stashes = { 'wip clear' },
    steps = {
      { open = 'stash' },
      { await_text = 'wip clear' },
      { focus = 'diff' },
      { keys = 'C' },
      { await_text = 'Clear all stashes?' },
      { keys = 'n<CR>' },
    },
    assert = function(ctx)
      assert.is_truthy(ctx.world:git(ctx.repo, 'stash', 'list'):find('wip clear', 1, true))
    end,
  })

  scenario.flow('clear removes the stash when confirmed', {
    files = { ['file.txt'] = { 'base' } },
    changes = { ['file.txt'] = { 'stashed edit' } },
    stashes = { 'wip clear' },
    steps = {
      { open = 'stash' },
      { await_text = 'wip clear' },
      { focus = 'diff' },
      { keys = 'C' },
      { await_text = 'Clear all stashes?' },
      { keys = 'y<CR>' },
    },
    assert = function(ctx)
      assert.are.same('', ctx.world:git(ctx.repo, 'stash', 'list'))
    end,
  })
end)
