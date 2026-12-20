local lazy = require('vgit.core.lazy')
local runtime = require('vgit.core.task')

local env = lazy('vgit.core.env')
local Spawn = lazy('vgit.core.Spawn')
local GitTask = lazy('vgit.git.GitTask')
local console = lazy('vgit.core.console')
local git_setting = lazy('vgit.settings.git')

local gitcli = {}

function gitcli._build_args(args, opts)
  local effective_args = { '--no-optional-locks', '-c', 'core.quotepath=false' }

  for _, entry in ipairs(opts.config or {}) do
    effective_args[#effective_args + 1] = '-c'
    effective_args[#effective_args + 1] = entry
  end

  return vim.list_extend(effective_args, args)
end

function gitcli._build_env(opts)
  local spawn_env = env.get_all()

  if not opts.env then return spawn_env end

  return vim.list_extend(vim.list_extend({}, spawn_env), opts.env)
end

function gitcli._spawn(command, args, opts)
  local outcome = { stdout = {}, stderr = {} }

  outcome.code, outcome.signal, outcome.spawn_err = runtime.await(function(done)
    return Spawn({
      command = command,
      args = args,
      env = gitcli._build_env(opts),
      stdin = opts.stdin,
      on_stderr = function(line)
        outcome.stderr[#outcome.stderr + 1] = line
      end,
      on_stdout = function(line)
        outcome.stdout[#outcome.stdout + 1] = line
      end,
      on_exit = function(code, signal, spawn_err)
        done(code, signal, spawn_err)
      end,
    }):start()
  end)

  return outcome
end

function gitcli._find_failure(cmd_str, outcome, opts)
  local code, stdout, stderr = outcome.code, outcome.stdout, outcome.stderr

  if outcome.spawn_err then return { string.format('could not start git (%s): %s', cmd_str, outcome.spawn_err) } end
  if outcome.signal and outcome.signal ~= 0 then
    return #stderr > 0 and stderr or { string.format('git killed by signal %d (%s)', outcome.signal, cmd_str) }
  end
  if code == 0 then return nil end
  if #stderr ~= 0 then return stderr end
  if #stdout ~= 0 or opts.allow_nonzero then return nil end

  return { string.format('git exited with code %s (%s)', tostring(code), cmd_str) }
end

function gitcli._log_failure(cmd_str, code, lines)
  local log_lines = { cmd_str .. ' (exit=' .. tostring(code) .. ')' }

  for _, line in ipairs(lines) do
    log_lines[#log_lines + 1] = line
  end

  console.debug.error(log_lines)
end

function gitcli._run(args, opts)
  opts = opts or {}

  local command = git_setting:get('cmd')
  local effective_args = gitcli._build_args(args, opts)
  local outcome = gitcli._spawn(command, effective_args, opts)
  local cmd_str = command .. ' ' .. table.concat(effective_args, ' ')
  local failure = gitcli._find_failure(cmd_str, outcome, opts)

  if failure then
    gitcli._log_failure(cmd_str, outcome.code, failure)
    return nil, failure, outcome.code
  end

  console.debug.info(cmd_str .. ' (exit=' .. tostring(outcome.code) .. ', ' .. #outcome.stdout .. ' lines)')

  return outcome.stdout, nil, outcome.code
end

function gitcli._build_wait_failure(args, reason)
  local cmd = 'git ' .. table.concat(args, ' ')

  return { string.format('git command did not complete (%s): %s', tostring(reason), cmd) }
end

gitcli.task = function(args, opts)
  return runtime
    .run(function()
      return gitcli._run(args, opts)
    end)
    :detach()
end

function gitcli.start(args, opts)
  opts = opts or {}

  return GitTask(gitcli.task(args, opts), function(task)
    local ok, result, err, code = task:pwait(opts.timeout)
    if not ok then
      if type(task.close) == 'function' then task:close() end
      return nil, gitcli._build_wait_failure(args, result), nil
    end

    return result, err, code
  end)
end

function gitcli.run(args, opts)
  return gitcli.start(args, opts):wait()
end

return gitcli
