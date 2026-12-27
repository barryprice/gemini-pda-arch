--!nonstrict
-- The control centre's tile for the mobile network, like those for Wi-Fi and Bluetooth: a click
-- switches it. Noctalia leaves the tile out where there is no modem.

local look = require("./look.luau")

local function render()
  local modem = noctalia.state.get("modem")
  if modem == nil then
    return
  end
  local glyph = look.glyph(modem)
  local says = modem.view == "starting" or modem.view == "on" and not modem.searching
  shortcut.setLabel(if says then look.status(modem) else noctalia.tr("tile.mobile"))
  shortcut.setIcon(glyph, glyph)
  shortcut.setActive(modem.on)
  shortcut.setEnabled(modem.canSwitch and not modem.busy)
end

function onClick()
  local modem = noctalia.state.get("modem")
  if modem and modem.canSwitch and not modem.busy then
    noctalia.state.set("request", { what = if modem.on then "off" else "on", at = noctalia.nowMs() })
  end
end

function onRightClick()
  noctalia.runAsync({ "noctalia", "msg", "panel-open", "control-center", "mobile" })
end

noctalia.setUpdateInterval(86400000)
noctalia.state.watch("modem", render)
render()
