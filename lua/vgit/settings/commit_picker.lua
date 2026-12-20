local lazy = require('vgit.core.lazy')

local Config = lazy('vgit.core.Config')

return Config({
  keymaps = {
    previous = { key = '-', desc = 'Previous page' },
    next = { key = '=', desc = 'Next page' },
  },
})
