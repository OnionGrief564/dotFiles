-- disable netrw at the very start of your init.lua (strongly advised)
--
-- vim.g.loaded_netrw = 1
-- vim.g.loaded_netrwPlugin = 1

-- The leader must be set before any keymap that uses <leader>.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.cmd('source ' .. vim.fn.stdpath("config") .. '/vim/without_plugins.vim')

-- Setting command to edit this file
vim.api.nvim_create_user_command('EditConfig', function()
  vim.cmd.edit(vim.fn.stdpath("config") .. '/init.lua')
end, { desc = 'Edit the config file' })

vim.opt.inccommand = 'split'
vim.opt.completeopt = { 'menuone', 'noselect', 'noinsert' }
vim.opt.mouse = 'a'
vim.opt.laststatus = 3
vim.opt.winborder = "solid"
vim.opt.guifont = 'FiraCode:h16'

-- Telescope
vim.keymap.set('n', '<c-p>', '<cmd>Telescope find_files<cr>')
vim.keymap.set('n', '//', '<cmd>Telescope live_grep<cr>')
vim.keymap.set('n', '<leader><Tab>', '<cmd>Telescope buffers<cr>')

-- Highlight Yank
vim.api.nvim_create_autocmd('TextYankPost', {
  callback = function() vim.highlight.on_yank() end,
  desc = "Briefly highlight yanked text"
})

vim.cmd.highlight({ "WinSeparator", "guibg=None" })

-- requires for lazy and other configs
require('config')

-- Chose random color Scheme
local Mycolors = { 'lucario', 'retrobox', 'badwolf', 'brogrammer', 'molokai', 'janah', 'nord', 'habamax' }

local function choose_random_colorscheme(colors)
  math.randomseed(os.time())
  local randIndex = math.random(#colors)
  local chosenColor = colors[randIndex]
  vim.cmd.colorscheme(chosenColor)
  return chosenColor
end

local function pick_random_colorscheme()
  local chosen = choose_random_colorscheme(Mycolors)
  vim.notify("Chose " .. chosen .. " Colorscheme")
end

pick_random_colorscheme()
vim.api.nvim_create_user_command('ChooseRandomColorScheme', function()
  pick_random_colorscheme()
end, {})

vim.cmd('let g:sneak#label = 1')

require('mini.operators').setup()
require('mini.pairs').setup()
