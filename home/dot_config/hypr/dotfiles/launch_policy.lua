local placement = require("hypr.dotfiles.placement")
local M = { manage_window = placement.manage }

function M.setup()
  if M.hdr then return M end
  M.hdr = require("hypr.dotfiles.hdr").setup()
  placement.setup()
  require("hypr.dotfiles.dnd").setup()
  return M
end

return M
