local show_command = require('vgit.cli.commands.show')

local eq = assert.are.same

describe('show_command:', function()
  it('should default commits to HEAD when no args', function()
    local opts = show_command.parse_args({})
    eq({ 'HEAD' }, opts.commits)
    eq({}, opts.flags)
    eq({}, opts.files)
  end)

  it('should parse commit hash', function()
    eq({ 'abc1234' }, show_command.parse_args({ 'abc1234' }).commits)
  end)

  it('should parse HEAD variant', function()
    eq({ 'HEAD~3' }, show_command.parse_args({ 'HEAD~3' }).commits)
  end)

  it('should parse flags', function()
    local opts = show_command.parse_args({ '--stat', '--name-only' })
    eq({ '--stat', '--name-only' }, opts.flags)
    eq({ 'HEAD' }, opts.commits)
  end)

  it('should parse commit with flags', function()
    local opts = show_command.parse_args({ '--stat', 'abc1234' })
    eq({ 'abc1234' }, opts.commits)
    eq({ '--stat' }, opts.flags)
  end)

  it('should keep every commit in order', function()
    eq({ 'first', 'second' }, show_command.parse_args({ 'first', 'second' }).commits)
  end)

  it('should treat everything after -- as files', function()
    local opts = show_command.parse_args({ 'abc1234', '--', 'a.lua', '--odd' })
    eq({ 'abc1234' }, opts.commits)
    eq({ 'a.lua', '--odd' }, opts.files)
    eq({}, opts.flags)
  end)
end)
