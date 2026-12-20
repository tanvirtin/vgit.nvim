local event = require('vgit.core.event')
local Buffer = require('vgit.core.Buffer')

local eq = assert.are.same

describe('event:', function()
  describe('on', function()
    it('should create an autocmd for the specified event', function()
      local callback_called = false
      event.on('BufRead', function()
        callback_called = true
      end)
      vim.api.nvim_exec_autocmds('BufRead', { modeline = false })

      assert.is_true(callback_called)
    end)
  end)

  describe('buffer_on', function()
    it('should create an autocmd for the specified buffer event', function()
      local callback_called = false
      local buffer = Buffer(0)
      event.buffer_on(buffer, 'BufRead', function()
        callback_called = true
      end)
      vim.api.nvim_exec_autocmds('BufRead', { buffer = buffer.bufnr, modeline = false })

      assert.is_true(callback_called)
    end)
  end)

  describe('custom_on', function()
    it('should create a custom autocmd for the specified event', function()
      local callback_called = false

      event.custom_on('CustomEvent', function()
        callback_called = true
      end)
      vim.api.nvim_exec_autocmds('User', { pattern = 'CustomEvent', modeline = false })

      assert.is_true(callback_called)
    end)
  end)

  describe('emit', function()
    it('should emit a custom event and call the associated callbacks', function()
      local callback_called = false

      event.custom_on('CustomEvent', function()
        callback_called = true
      end)
      event.emit('CustomEvent', {})

      assert.is_true(callback_called)
    end)

    it('should not run handlers nested when a handler re-emits the same event', function()
      local depth = 0
      local max_depth = 0
      local calls = 0

      local group = vim.api.nvim_create_augroup('VGitReentryTest', { clear = true })
      vim.api.nvim_create_autocmd('User', {
        group = group,
        pattern = 'ReentryEvent',
        callback = function()
          depth = depth + 1
          if depth > max_depth then max_depth = depth end
          calls = calls + 1
          if calls == 1 then event.emit('ReentryEvent', { pass = 2 }) end
          depth = depth - 1
        end,
      })

      event.emit('ReentryEvent', { pass = 1 })
      assert.are.equal(1, max_depth, 'handler must not run nested; reached depth ' .. max_depth)

      vim.wait(200, function()
        return calls >= 2
      end, 10)
      assert.are.equal(2, calls, 'the coalesced emit should run exactly once more')

      vim.api.nvim_del_augroup_by_name('VGitReentryTest')
    end)

    it('should run handlers immediately again once the outer emit returns', function()
      local calls = 0

      local group = vim.api.nvim_create_augroup('VGitReentryTest2', { clear = true })
      vim.api.nvim_create_autocmd('User', {
        group = group,
        pattern = 'ReentryEvent2',
        callback = function()
          calls = calls + 1
        end,
      })

      event.emit('ReentryEvent2', {})
      assert.are.equal(1, calls)
      event.emit('ReentryEvent2', {})
      assert.are.equal(2, calls)

      vim.api.nvim_del_augroup_by_name('VGitReentryTest2')
    end)
  end)

  describe('debounce', function()
    it('should execute first call immediately', function()
      local call_count = 0
      local debounced, cleanup = event.debounce(function()
        call_count = call_count + 1
      end, 100)

      debounced()
      assert.are.equal(1, call_count)
      cleanup()
    end)

    it('should defer second call within cooldown period', function()
      local call_count = 0
      local debounced, cleanup = event.debounce(function()
        call_count = call_count + 1
      end, 50)

      debounced()
      assert.are.equal(1, call_count)

      debounced()
      assert.are.equal(1, call_count)

      vim.wait(200, function()
        return call_count >= 2
      end, 10)
      assert.are.equal(2, call_count)

      cleanup()
    end)

    it('should forward arguments correctly', function()
      local received_args = {}
      local debounced, cleanup = event.debounce(function(a, b)
        received_args = { a, b }
      end, 100)

      debounced('hello', 42)
      assert.are.same({ 'hello', 42 }, received_args)
      cleanup()
    end)

    it('should refresh during a continuous burst instead of only at its end', function()
      local call_count = 0
      local debounced, cleanup = event.debounce(function()
        call_count = call_count + 1
      end, 30)

      for _ = 1, 12 do
        vim.wait(20, function()
          return false
        end, 5)
        debounced()
      end

      assert.is_true(call_count >= 3, 'expected intermediate refreshes during the burst, got ' .. call_count)

      cleanup()
    end)

    it('should coalesce calls into a single trailing run after the burst', function()
      local call_count = 0
      local debounced, cleanup = event.debounce(function()
        call_count = call_count + 1
      end, 30)

      for _ = 1, 5 do
        debounced()
      end

      vim.wait(200, function()
        return false
      end, 10)

      assert.are.equal(2, call_count)

      cleanup()
    end)

    it('cleanup should stop timer and reset state', function()
      local call_count = 0
      local debounced, cleanup = event.debounce(function()
        call_count = call_count + 1
      end, 50)

      debounced()
      assert.are.equal(1, call_count)

      debounced()
      assert.are.equal(1, call_count)

      cleanup()

      vim.wait(150, function()
        return false
      end, 10)
      assert.are.equal(1, call_count)
    end)
  end)

  describe('debounce_async', function()
    it('should return debounced function and cleanup function', function()
      local debounced, cleanup = event.debounce_async(function() end, 100)

      assert.is_function(debounced)
      assert.is_function(cleanup)
      cleanup()
    end)
  end)

  describe('debounce_trailing', function()
    it('should NOT execute first call immediately', function()
      local call_count = 0
      local debounced, cleanup = event.debounce_trailing(function()
        call_count = call_count + 1
      end, 50)

      debounced()
      assert.are.equal(0, call_count)

      vim.wait(200, function()
        return call_count >= 1
      end, 10)
      assert.are.equal(1, call_count)

      cleanup()
    end)

    it('should only fire once after rapid calls', function()
      local call_count = 0
      local debounced, cleanup = event.debounce_trailing(function()
        call_count = call_count + 1
      end, 50)

      debounced()
      debounced()
      debounced()
      assert.are.equal(0, call_count)

      vim.wait(200, function()
        return call_count >= 1
      end, 10)
      assert.are.equal(1, call_count)

      cleanup()
    end)

    it('should forward the last arguments', function()
      local received_args = {}
      local debounced, cleanup = event.debounce_trailing(function(a, b)
        received_args = { a, b }
      end, 50)

      debounced('first', 1)
      debounced('second', 2)
      debounced('last', 3)

      vim.wait(200, function()
        return #received_args > 0
      end, 10)
      assert.are.same({ 'last', 3 }, received_args)

      cleanup()
    end)

    it('cleanup should cancel pending invocation', function()
      local call_count = 0
      local debounced, cleanup = event.debounce_trailing(function()
        call_count = call_count + 1
      end, 50)

      debounced()
      cleanup()

      vim.wait(150, function()
        return false
      end, 10)
      assert.are.equal(0, call_count)
    end)
  end)

  describe('debounce_trailing_async', function()
    it('should return debounced function and cleanup function', function()
      local debounced, cleanup = event.debounce_trailing_async(function() end, 100)

      assert.is_function(debounced)
      assert.is_function(cleanup)
      cleanup()
    end)
  end)

  describe('custom_on cleanup', function()
    it('should remove autocmd when cleanup is called', function()
      local call_count = 0
      local cleanup = event.custom_on('TestCleanupEvent', function()
        call_count = call_count + 1
      end)

      event.emit('TestCleanupEvent', {})
      assert.are.equal(1, call_count)

      cleanup()

      pcall(event.emit, 'TestCleanupEvent', {})
      assert.are.equal(1, call_count)
    end)

    it('should be safe to call cleanup twice', function()
      local cleanup = event.custom_on('TestDoubleCleanup', function() end)

      cleanup()

      assert.has_no.errors(function()
        cleanup()
      end)
    end)
  end)

  describe('disposable_on', function()
    it('should remove augroup when cleanup is called', function()
      local call_count = 0
      local cleanup = event.disposable_on('BufRead', function()
        call_count = call_count + 1
      end)

      vim.api.nvim_exec_autocmds('BufRead', { modeline = false })
      assert.are.equal(1, call_count)

      cleanup()

      vim.api.nvim_exec_autocmds('BufRead', { modeline = false })
      assert.are.equal(1, call_count)
    end)

    it('should be safe to call cleanup twice', function()
      local cleanup = event.disposable_on('BufRead', function() end)

      cleanup()

      assert.has_no.errors(function()
        cleanup()
      end)
    end)
  end)

  describe('VGitDirChanged', function()
    it('should be emittable and receivable via custom_on', function()
      local received = false
      event.custom_on('VGitDirChanged', function()
        received = true
      end)
      event.emit('VGitDirChanged', {})
      assert.is_true(received)
    end)

    it('should emit VGitDirChanged for global DirChanged scope', function()
      local count = 0
      event.custom_on('VGitDirChanged', function()
        count = count + 1
      end)
      event.on({ 'DirChanged' }, function(args)
        if args.match ~= 'global' then return end
        event.emit('VGitDirChanged', {})
      end)
      vim.api.nvim_exec_autocmds('DirChanged', { pattern = 'global', modeline = false })
      eq(count, 1)
    end)

    it('should not emit VGitDirChanged for local DirChanged scope', function()
      local count = 0
      event.custom_on('VGitDirChanged', function()
        count = count + 1
      end)
      event.on({ 'DirChanged' }, function(args)
        if args.match ~= 'global' then return end
        event.emit('VGitDirChanged', {})
      end)
      vim.api.nvim_exec_autocmds('DirChanged', { pattern = 'local', modeline = false })
      eq(count, 0)
    end)

    it('should not emit VGitDirChanged for tab DirChanged scope', function()
      local count = 0
      event.custom_on('VGitDirChanged', function()
        count = count + 1
      end)
      event.on({ 'DirChanged' }, function(args)
        if args.match ~= 'global' then return end
        event.emit('VGitDirChanged', {})
      end)
      vim.api.nvim_exec_autocmds('DirChanged', { pattern = 'tab', modeline = false })
      eq(count, 0)
    end)
  end)

  describe('watch', function()
    it('should coalesce a burst of fs events into one VGitSync', function()
      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir .. '/refs/heads', 'p')
      local count, sync = 0, nil
      local cleanup = event.custom_on('VGitSync', function(args)
        count = count + 1
        sync = args.data
      end)

      event.watch(dir)
      vim.wait(30, function()
        return false
      end, 5)
      for i = 1, 10 do
        vim.fn.writefile({ 'content' }, string.format('%s/refs/heads/branch%d', dir, i))
      end

      vim.wait(1000, function()
        return count > 0
      end, 10)
      vim.wait(200, function()
        return false
      end, 10)

      eq(count, 1)
      eq(dir, sync.git_dir)
      assert.is_string(sync.filename)
      assert.is_table(sync.event_name)

      cleanup()
      event.reset()
      vim.fn.delete(dir, 'rf')
    end)

    it('should stop a pending timer when close_handles runs', function()
      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir, 'p')
      local count = 0
      local cleanup = event.custom_on('VGitSync', function()
        count = count + 1
      end)

      event.watch(dir)
      vim.wait(30, function()
        return false
      end, 5)
      vim.fn.writefile({ 'content' }, dir .. '/index')
      vim.wait(40, function()
        return false
      end, 5)
      event.reset()
      vim.wait(300, function()
        return false
      end, 10)

      eq(count, 0)

      cleanup()
      vim.fn.delete(dir, 'rf')
    end)
  end)
end)
