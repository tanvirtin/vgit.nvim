local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h:h')
vim.opt.runtimepath:prepend(root)

local devicons = vim.fn.expand('~/.local/share/nvim/lazy/nvim-web-devicons')
if vim.fn.isdirectory(devicons) == 1 then vim.opt.runtimepath:append(devicons) end

vim.g.mapleader = ' '
vim.o.termguicolors = true
vim.o.number = true
vim.o.signcolumn = 'yes'
vim.o.laststatus = 3
vim.o.cmdheight = 1
vim.o.showmode = false
vim.o.swapfile = false
vim.o.shadafile = 'NONE'
vim.o.updatetime = 200
vim.o.cursorline = true
vim.o.fillchars = 'eob: '
vim.cmd.colorscheme('default')
vim.api.nvim_set_hl(0, 'DiffDelete', { bg = '#4b1d24', fg = '#f0a0a8' })
vim.api.nvim_set_hl(0, 'DiffAdd', { bg = '#1d4b2a' })
vim.api.nvim_set_hl(0, 'DiffChange', { bg = '#1d3557' })

vim.api.nvim_create_autocmd('FileType', {
  callback = function(args)
    pcall(vim.treesitter.start, args.buf)
  end,
})

pcall(function()
  require('nvim-web-devicons').setup()
end)

require('vgit').setup({
  keymaps = {
    ['n <C-k>'] = 'hunk_up',
    ['n <C-j>'] = 'hunk_down',
    ['n <leader>gs'] = 'buffer_hunk_stage',
    ['n <leader>gr'] = 'buffer_hunk_reset',
    ['n <leader>gb'] = function()
      vim.cmd('VGit blame')
    end,
    ['n <leader>gp'] = function()
      vim.cmd('VGit hunk')
    end,
    ['n <leader>co'] = 'buffer_conflict_accept_current',
    ['n <leader>ct'] = 'buffer_conflict_accept_incoming',
    ['n <leader>cb'] = 'buffer_conflict_accept_both',
  },
  settings = {
    live_blame = { enabled = false },
  },
})
