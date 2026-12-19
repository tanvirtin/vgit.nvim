local remote = require('vgit.cli.commands.remote')
local test_repo = require('tests.helpers.test_repo')
local GitRepository = require('vgit.git.GitRepository')
local async = require('tests.helpers.async')({ it = it, after_each = after_each })

describe('remote command', function()
  local source, target
  async.after_each(function()
    if source then test_repo.cleanup(source) end
    if target then test_repo.cleanup(target) end
  end)

  async.it('manages a local remote and exchanges commits', function()
    source = assert(test_repo.create_repo({ files = { ['a'] = 'one' }, initial_commit = true }))
    target = assert(test_repo.create_repo({ files = { ['b'] = 'two' }, initial_commit = true }))
    local repo = GitRepository(test_repo.get_path(source))
    local function run(...)
      local result, err = remote.run(repo, { ... })
      assert.is_nil(err)
      return result
    end
    run('add', 'upstream', test_repo.get_path(target))
    run('rename', 'upstream', 'origin')
    assert.equals('origin', run('list'))
    run('push', 'origin', 'HEAD:refs/heads/test-transfer')
    run('fetch', 'origin')
    run('pull', 'origin', 'test-transfer')
    run('remove', 'origin')
    assert.equals('No remotes', run())
  end)

  it('rejects flags in place of remote names', function()
    local _, err = remote.run({}, { 'push', '--force' })
    assert.is_not_nil(err)
  end)
end)
