local Spawn = require('vgit.core.Spawn')

local eq = assert.are.same

describe('Spawn:', function()
  describe('constructor', function()
    it('should construct Spawn with specifications', function()
      Spawn({
        command = 'ls',
        args = { '-l' },
        on_stderr = function() end,
        on_stdout = function() end,
        on_exit = function() end,
      })
    end)
  end)

  describe('line processing', function()
    it('handles split chunks and empty lines', function()
      local spawn = Spawn({
        command = 'echo',
        args = { 'test' },
        on_stdout = function() end,
        on_stderr = function() end,
        on_exit = function() end,
      })

      local output = {}

      spawn:process_chunk('line1\nline2\nline3', spawn.stdout_buffer, function(line)
        table.insert(output, line)
      end)
      spawn:process_chunk('\nline4', spawn.stdout_buffer, function(line)
        table.insert(output, line)
      end)
      spawn:process_chunk('\nline5\nline6\n', spawn.stdout_buffer, function(line)
        table.insert(output, line)
      end)

      eq(output, {
        'line1',
        'line2',
        'line3',
        'line4',
        'line5',
        'line6',
      })
    end)
  end)

  describe('line splitting across chunks', function()
    it('joins a line spread over several chunks and flushes the unterminated tail', function()
      local spawn = Spawn({ command = 'true', args = {} })
      local output = {}
      local push = function(line)
        output[#output + 1] = line
      end

      spawn:process_chunk('he', spawn.stdout_buffer, push)
      spawn:process_chunk('ll', spawn.stdout_buffer, push)
      spawn:process_chunk('o\n\nwor', spawn.stdout_buffer, push)
      spawn:process_chunk('ld', spawn.stdout_buffer, push)
      eq({ 'hello', '' }, output)

      spawn:flush(spawn.stdout_buffer, push)
      eq({ 'hello', '', 'world' }, output)
    end)
  end)

  describe('start', function()
    it('spawns process and pipes stdout', function()
      local stdout = {}
      local exited = false

      Spawn({
        command = 'ls',
        args = { '-l' },
        on_stderr = function() end,
        on_stdout = function(line)
          if line ~= '' then table.insert(stdout, line) end
        end,
        on_exit = function()
          exited = true
        end,
      }):start()

      vim.wait(5000, function()
        return exited
      end, 50)
      assert.is_true(exited, 'on_exit should have been called')
      assert.is_true(#stdout > 0, 'should have received stdout output')
    end)

    it('writes stdin to the process', function()
      local stdout = {}
      local exited = false

      Spawn({
        command = 'cat',
        args = {},
        stdin = 'first\nsecond\n',
        on_stderr = function() end,
        on_stdout = function(line)
          if line ~= '' then table.insert(stdout, line) end
        end,
        on_exit = function()
          exited = true
        end,
      }):start()

      vim.wait(5000, function()
        return exited
      end, 50)
      assert.are.same({ 'first', 'second' }, stdout)
    end)

    it('pipes stderr correctly', function()
      local stderr = {}
      local exited = false

      Spawn({
        command = 'ls',
        args = { '-invalid-flag' },
        on_stderr = function(line)
          if line ~= '' then table.insert(stderr, line) end
        end,
        on_stdout = function() end,
        on_exit = function()
          exited = true
        end,
      }):start()

      vim.wait(5000, function()
        return exited
      end, 50)
      assert.is_true(exited, 'on_exit should have been called')
      assert.is_true(#stderr > 0, 'should have received stderr output')
    end)

    it('should wait for both pipes to reach EOF before calling on_exit', function()
      local original_spawn = vim.uv.spawn
      local original_new_pipe = vim.uv.new_pipe
      local pipes = {}
      local captured_exit
      local lines = {}
      local exits = {}

      local function make_pipe()
        local pipe = { closed = false, read_cb = nil }
        function pipe:read_start(callback)
          self.read_cb = callback
        end
        function pipe:read_stop() end
        function pipe:close()
          self.closed = true
        end
        function pipe:is_closing()
          return self.closed
        end
        function pipe:write() end
        function pipe:shutdown(callback)
          if callback then callback() end
        end
        return pipe
      end

      local fake_handle = { closed = false }
      function fake_handle:is_closing()
        return self.closed
      end
      function fake_handle:close()
        self.closed = true
      end

      vim.uv.new_pipe = function()
        local pipe = make_pipe()
        pipes[#pipes + 1] = pipe
        return pipe
      end
      vim.uv.spawn = function(_, _, callback)
        captured_exit = callback
        return fake_handle
      end

      Spawn({
        command = 'fake',
        args = {},
        on_stdout = function(line)
          lines[#lines + 1] = line
        end,
        on_stderr = function() end,
        on_exit = function(code, signal)
          exits[#exits + 1] = { code = code, signal = signal, lines = vim.deepcopy(lines) }
        end,
      }):start()

      captured_exit(3, 0)
      vim.wait(200, function()
        return false
      end, 20)
      local closed_after_exit = pipes[1].closed or pipes[2].closed
      local exits_after_exit = #exits

      pipes[1].read_cb(nil, 'one\ntwo')
      pipes[1].read_cb(nil, nil)
      local closed_stdout_at_eof = pipes[1].closed
      local exits_before_stderr_done = #exits

      pipes[2].read_cb('read failed', 'ignored\n')
      pipes[2].read_cb(nil, nil)
      local waited = vim.wait(5000, function()
        return #exits > 0
      end, 20)

      vim.uv.spawn = original_spawn
      vim.uv.new_pipe = original_new_pipe

      assert.is_true(waited, 'on_exit should have been called after both pipes reached EOF')
      eq(false, closed_after_exit)
      eq(0, exits_after_exit)
      eq(true, closed_stdout_at_eof)
      eq(0, exits_before_stderr_done)
      eq({ { code = 3, signal = 0, lines = { 'one', 'two' } } }, exits)
    end)

    it('should deliver all buffered stdout before on_exit', function()
      local stdout = {}
      local exited = false
      local captured_code
      local lines_at_exit = 0

      Spawn({
        command = 'sh',
        args = { '-c', 'i=1; while [ $i -le 3000 ]; do echo $i; i=$((i+1)); done' },
        on_stderr = function() end,
        on_stdout = function(line)
          stdout[#stdout + 1] = line
        end,
        on_exit = function(code)
          captured_code = code
          lines_at_exit = #stdout
          exited = true
        end,
      }):start()

      vim.wait(5000, function()
        return exited
      end, 50)

      assert.is_true(exited, 'on_exit should have been called')
      eq(0, captured_code)
      eq(3000, #stdout)
      eq('3000', stdout[#stdout])
      eq(3000, lines_at_exit)
    end)

    it('should flush an unterminated stdout tail before on_exit', function()
      local stdout = {}
      local exited = false
      local lines_at_exit

      Spawn({
        command = 'printf',
        args = { 'tail-without-newline' },
        on_stderr = function() end,
        on_stdout = function(line)
          stdout[#stdout + 1] = line
        end,
        on_exit = function()
          lines_at_exit = vim.deepcopy(stdout)
          exited = true
        end,
      }):start()

      vim.wait(5000, function()
        return exited
      end, 50)

      assert.is_true(exited, 'on_exit should have been called')
      eq({ 'tail-without-newline' }, lines_at_exit)
      eq({ 'tail-without-newline' }, stdout)
    end)

    it('should report the spawn error to on_stderr and on_exit when the command cannot start', function()
      local stderr = {}
      local exits = {}

      Spawn({
        command = '/nonexistent/vgit-spawn-xyz',
        args = {},
        on_stderr = function(line)
          stderr[#stderr + 1] = line
        end,
        on_stdout = function() end,
        on_exit = function(code, signal, spawn_err)
          exits[#exits + 1] = { code = code, signal = signal, err = spawn_err }
        end,
      }):start()

      vim.wait(5000, function()
        return #exits > 0
      end, 50)

      eq(1, #exits)
      eq(1, exits[1].code)
      eq(0, exits[1].signal)
      assert.matches('ENOENT', exits[1].err)
      assert.is_true(#stderr > 0, 'should have received the spawn error on stderr')
      assert.matches('ENOENT', stderr[1])
    end)

    it('should finish after a grace period when a descendant keeps the output open', function()
      local grace = Spawn.EOF_GRACE_MS
      local stdout = {}
      local exited = false

      Spawn.EOF_GRACE_MS = 100

      Spawn({
        command = 'sh',
        args = { '-c', 'sleep 30 & echo done' },
        on_stderr = function() end,
        on_stdout = function(line)
          stdout[#stdout + 1] = line
        end,
        on_exit = function()
          exited = true
        end,
      }):start()

      vim.wait(5000, function()
        return exited
      end, 20)

      Spawn.EOF_GRACE_MS = grace

      assert.is_true(exited, 'on_exit should have been called once the grace period ended')
      eq({ 'done' }, stdout)
    end)

    it('should start the process without a controlling terminal', function()
      local original_spawn = vim.uv.spawn
      local options

      vim.uv.spawn = function(_, opts)
        options = opts
        return nil, 'ENOENT'
      end

      Spawn({ command = 'git', args = {}, on_exit = function() end }):start()

      vim.uv.spawn = original_spawn

      eq(true, options.detached)
    end)

    it('should forward the signal to on_exit', function()
      local exited = false
      local captured_code
      local captured_signal

      Spawn({
        command = 'sh',
        args = { '-c', 'kill -9 $$' },
        on_stderr = function() end,
        on_stdout = function() end,
        on_exit = function(code, signal)
          captured_code = code
          captured_signal = signal
          exited = true
        end,
      }):start()

      vim.wait(5000, function()
        return exited
      end, 50)

      assert.is_true(exited, 'on_exit should have been called')
      eq(0, captured_code)
      eq(9, captured_signal)
    end)
  end)
end)
