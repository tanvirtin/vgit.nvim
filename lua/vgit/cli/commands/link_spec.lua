local link = require('vgit.cli.commands.link')

describe('file permalinks', function()
  it('escapes file paths and selects GitHub lines', function()
    assert.equals(
      'https://github.com/org/repo/blob/abc/a%20b/%23.txt#L2-L4',
      link.build_url('git@github.com:org/repo.git', 'abc', 'a b/#.txt', { 2, 4 })
    )
  end)

  it('strips credentials and supports GitLab subgroups', function()
    assert.equals(
      'https://gitlab.com/team/sub/repo/-/blob/abc/file#L3',
      link.build_url('https://user:secret@gitlab.com/team/sub/repo.git', 'abc', 'file', { 3, 3 })
    )
  end)

  it('rejects local paths', function()
    assert.is_nil(link.build_url('/tmp/repo', 'abc', 'file', { 1, 1 }))
  end)
end)
