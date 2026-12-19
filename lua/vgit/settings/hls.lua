local lazy = require('vgit.core.lazy')

local Color = lazy('vgit.core.Color')
local Config = lazy('vgit.core.Config')

return Config({
  GitCount = 'Keyword',
  GitSymbol = function()
    return {
      fg = Color({ name = 'CursorLineNr', attribute = 'fg' }):get(),
      override = false,
    }
  end,
  GitTitle = 'Directory',
  GitSelected = function()
    return {
      bg = Color({ name = 'QuickfixLine', attribute = 'bg' }):get(),
      fg = Color({ name = 'QuickfixLine', attribute = 'fg' }):get(),
      gui = 'italic',
      override = false,
    }
  end,
  GitBackground = function()
    return {
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(8):get(),
      fg = Color({ name = 'Normal', attribute = 'fg' }):get(),
      override = false,
    }
  end,
  GitAppBar = function()
    return {
      bg = Color({ name = 'StatusLine', attribute = 'bg' }):darken(90):get(),
      fg = Color({ name = 'StatusLine', attribute = 'fg' }):get(),
      override = false,
    }
  end,
  GitHeader = function()
    return {
      bg = Color({ name = 'StatusLine', attribute = 'bg' }):darken(90):get(),
      fg = Color({ name = 'StatusLine', attribute = 'fg' }):get(),
      override = false,
    }
  end,
  GitFooter = function()
    return {
      bg = Color({ name = 'StatusLine', attribute = 'bg' }):darken(90):get(),
      fg = Color({ name = 'StatusLine', attribute = 'fg' }):get(),
      override = false,
    }
  end,
  GitBorder = function()
    return {
      bg = Color({ name = 'LineNr', attribute = 'bg' }):darken(5):get(),
      fg = Color({ name = 'LineNr', attribute = 'fg' }):darken(5):get(),
      override = false,
    }
  end,
  VGitBorder = function()
    return {
      bg = Color({ name = 'StatusLine', attribute = 'bg' }):darken(90):get(),
      fg = Color({ name = 'StatusLine', attribute = 'fg' }):darken(90):get(),
      override = false,
    }
  end,
  GitLineNr = function()
    return {
      bg = Color({ name = 'LineNr', attribute = 'bg' }):darken(8):get(),
      fg = Color({ name = 'LineNr', attribute = 'fg' }):darken(8):get(),
      override = false,
    }
  end,
  GitComment = function()
    return {
      bg = Color({ name = 'Comment', attribute = 'bg' }):get(),
      fg = Color({ name = 'Comment', attribute = 'fg' }):get(),
      override = false,
    }
  end,
  GitSignsAdd = function()
    return {
      fg = Color({ name = 'DiffAdd', attribute = 'bg' }):lighten(200):get(),
      override = false,
    }
  end,
  GitSignsChange = {
    fg = '#7AA6DA',
    override = false,
  },
  GitSignsDelete = function()
    return {
      fg = Color({ name = 'DiffDelete', attribute = 'bg' }):lighten(200):get(),
      override = false,
    }
  end,
  GitSignsAddLn = 'DiffAdd',
  GitSignsDeleteLn = 'DiffDelete',
  GitWordAdd = function()
    return {
      bg = Color({ name = 'DiffAdd', attribute = 'bg' }):lighten(50):get(),
      override = false,
    }
  end,
  GitWordDelete = function()
    return {
      bg = Color({ name = 'DiffDelete', attribute = 'bg' }):lighten(50):get(),
      override = false,
    }
  end,
  GitConflictCurrentMark = function()
    return {
      bg = Color({ name = 'DiffAdd', attribute = 'bg' }):lighten(20):get(),
      override = false,
    }
  end,
  GitConflictAncestorMark = function()
    return {
      bg = Color({ name = 'Visual', attribute = 'bg' }):darken(10):get(),
      override = false,
    }
  end,
  GitConflictIncomingMark = function()
    return {
      bg = Color({ name = 'DiffChange', attribute = 'bg' }):lighten(20):get(),
      override = false,
    }
  end,
  GitConflictCurrent = function()
    return {
      bg = Color({ name = 'DiffAdd', attribute = 'bg' }):darken(20):get(),
      override = false,
    }
  end,
  GitConflictAncestor = function()
    return {
      bg = Color({ name = 'Visual', attribute = 'bg' }):darken(15):get(),
      override = false,
    }
  end,
  GitConflictMiddle = function()
    return {
      bg = Color({ name = 'Visual', attribute = 'bg' }):darken(30):get(),
      override = false,
    }
  end,
  GitConflictIncoming = function()
    return {
      bg = Color({ name = 'DiffChange', attribute = 'bg' }):darken(20):get(),
      override = false,
    }
  end,
  GitPatchHeader = function()
    return {
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(15):get(),
      override = false,
    }
  end,
  GitPatchHeaderMarker = function()
    return {
      fg = Color({ name = 'Comment', attribute = 'fg' }):get(),
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(15):get(),
      override = false,
    }
  end,
  GitPatchHeaderRemove = function()
    return {
      fg = Color({ name = 'DiffDelete', attribute = 'bg' }):lighten(200):get(),
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(15):get(),
      override = false,
    }
  end,
  GitPatchHeaderAdd = function()
    return {
      fg = Color({ name = 'DiffAdd', attribute = 'bg' }):lighten(200):get(),
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(15):get(),
      override = false,
    }
  end,
  GitPatchContext = function()
    return {
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(5):get(),
      override = false,
    }
  end,
  GitPatchFileHeader = function()
    return {
      fg = Color({ name = 'Directory', attribute = 'fg' }):get(),
      gui = 'bold',
      override = false,
    }
  end,
  GitPatchSeparator = function()
    return {
      fg = Color({ name = 'Comment', attribute = 'fg' }):darken(20):get(),
      override = false,
    }
  end,
  GitBlameEven = function()
    return {
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(4):get(),
      override = false,
    }
  end,
  GitBlameOdd = function()
    return {
      bg = Color({ name = 'Normal', attribute = 'bg' }):darken(12):get(),
      override = false,
    }
  end,
  VGitIconDefault = { fg = '#6D8086', override = false },
  VGitIconGit = { fg = '#E0522D', override = false },
  VGitIconConfig = { fg = '#6D8086', override = false },
  VGitIconEnv = { fg = '#C7A500', override = false },
  VGitIconDocker = { fg = '#458EE6', override = false },
  VGitIconBuild = { fg = '#6D8086', override = false },
  VGitIconLicense = { fg = '#C4A000', override = false },
  VGitIconReadme = { fg = '#7A8A9A', override = false },
  VGitIconNode = { fg = '#E8274B', override = false },
  VGitIconLock = { fg = '#9CA3AF', override = false },
  VGitIconLua = { fg = '#3B82C4', override = false },
  VGitIconPython = { fg = '#D9A400', override = false },
  VGitIconJavaScript = { fg = '#B8A000', override = false },
  VGitIconReact = { fg = '#17A9C4', override = false },
  VGitIconTypeScript = { fg = '#2F74C0', override = false },
  VGitIconJson = { fg = '#B8A000', override = false },
  VGitIconMarkdown = { fg = '#8A94A6', override = false },
  VGitIconShell = { fg = '#4FA83D', override = false },
  VGitIconYaml = { fg = '#C83E3E', override = false },
  VGitIconToml = { fg = '#B4532A', override = false },
  VGitIconGo = { fg = '#00A6CC', override = false },
  VGitIconRust = { fg = '#C77A52', override = false },
  VGitIconC = { fg = '#599EFF', override = false },
  VGitIconCpp = { fg = '#519ABA', override = false },
  VGitIconJava = { fg = '#CC3E44', override = false },
  VGitIconRuby = { fg = '#CC342D', override = false },
  VGitIconPhp = { fg = '#A074C4', override = false },
  VGitIconHtml = { fg = '#E44D26', override = false },
  VGitIconCss = { fg = '#A074C4', override = false },
  VGitIconScss = { fg = '#F55385', override = false },
  VGitIconSql = { fg = '#8B98A8', override = false },
  VGitIconXml = { fg = '#E37933', override = false },
  VGitIconText = { fg = '#4FA83D', override = false },
  VGitIconVim = { fg = '#2AAE4A', override = false },
  VGitIconImage = { fg = '#A074C4', override = false },
  VGitIconSvg = { fg = '#E09A1A', override = false },
  VGitIconPdf = { fg = '#D14B4B', override = false },
  VGitIconArchive = { fg = '#D99A1A', override = false },
})
