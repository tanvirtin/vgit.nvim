local eq = assert.are.same

describe('icons:', function()
  local icons

  before_each(function()
    package.loaded['vgit.core.icons'] = nil
    icons = require('vgit.core.icons')
  end)

  describe('get', function()
    it('returns the built-in icon for a known extension', function()
      local icon, hl = icons.get('src/init.lua')
      assert.equals('', icon)
      assert.equals('VGitIconLua', hl)
    end)

    it('matches filenames before extensions', function()
      local icon, hl = icons.get('package.json')
      assert.equals('', icon)
      assert.equals('VGitIconNode', hl)
    end)

    it('matches case-insensitively', function()
      local icon, hl = icons.get('README.MD')
      assert.equals('󰂺', icon)
      assert.equals('VGitIconReadme', hl)
    end)

    it('matches compound extensions', function()
      local icon, hl = icons.get('types.d.ts')
      assert.equals('', icon)
      assert.equals('VGitIconTypeScript', hl)
    end)

    it('handles Windows paths', function()
      local icon, hl = icons.get('src\\init.lua')
      assert.equals('', icon)
      assert.equals('VGitIconLua', hl)
    end)

    it('falls back to the default icon for unknown files', function()
      local icon, hl = icons.get('archive.unknownext')
      assert.equals('', icon)
      assert.equals('VGitIconDefault', hl)
    end)

    it('falls back to the default icon for an empty name', function()
      local icon, hl = icons.get('')
      assert.equals('', icon)
      assert.equals('VGitIconDefault', hl)
    end)
  end)

  describe('data', function()
    it('defines a highlight group for every icon', function()
      local data = require('vgit.core.icons_data')
      local hls = require('vgit.settings.hls')

      local function check(icon)
        assert.is_table(hls.data[icon.hl], 'missing highlight group: ' .. tostring(icon.hl))
      end

      check(data.default)
      for _, icon in pairs(data.filenames) do
        check(icon)
      end
      for _, icon in pairs(data.extensions) do
        check(icon)
      end
      eq(true, true)
    end)
  end)
end)
