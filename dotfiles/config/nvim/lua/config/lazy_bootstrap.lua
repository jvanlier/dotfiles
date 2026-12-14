local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
local lazy_commit = "85c7ff3711b730b4030d03144f6db6375044ae82" -- v11.17.5

if not vim.loop.fs_stat(lazypath) then
  vim.fn.mkdir(lazypath, "p")
  vim.fn.system({ "git", "-C", lazypath, "init", "-q" })
  vim.fn.system({ "git", "-C", lazypath, "remote", "add", "origin", "https://github.com/folke/lazy.nvim.git" })
  vim.fn.system({ "git", "-C", lazypath, "fetch", "--filter=blob:none", "--depth=1", "origin", lazy_commit })
  vim.fn.system({ "git", "-C", lazypath, "checkout", "-q", "FETCH_HEAD" })
end

vim.opt.rtp:prepend(lazypath)

require("lazy").setup("config.plugins", {
  change_detection = { notify = false },
  rocks = { enabled = false },
})
