--!nonstrict
-- How a state looks, for the icon and the panel. The signs are those of Noctalia's own Network tab.

local M = {}

function M.glyph(modem)
  if modem.view == "no-sim" or modem.view == "pin" or modem.view == "puk" or modem.view == "choose" then
    return "device-sim"
  end
  -- Starting takes about 20 seconds: no struck-out sign while the switch is on.
  if modem.view ~= "on" and modem.view ~= "starting" then
    return "cell-signal-off"
  end
  if modem.view == "starting" or modem.searching then
    return "cell-signal-1"
  end
  -- The steps of Noctalia's Wi-Fi and cellular icons.
  local signal = modem.signal or 0
  return if signal >= 80
    then "cell-signal-5"
    elseif signal >= 60 then "cell-signal-4"
    elseif signal >= 35 then "cell-signal-3"
    elseif signal >= 15 then "cell-signal-2"
    else "cell-signal-1"
end

function M.status(modem)
  if modem.view == "on" then
    if modem.searching then
      return noctalia.tr("state.searching")
    end
    return if modem.operator and modem.operator ~= "" then modem.operator else noctalia.tr("state.registered")
  end
  return noctalia.tr("state." .. modem.view)
end

function M.detail(modem)
  if modem.view == "flight" and modem.noSim then
    return noctalia.tr("state.no-sim")
  end
  if modem.view ~= "on" or modem.searching then
    return ""
  end
  local parts = {}
  if modem.roaming then
    table.insert(parts, noctalia.tr("roaming"))
  end
  if modem.technology then
    table.insert(parts, modem.technology)
  end
  table.insert(parts, `{modem.signal}%`)
  return table.concat(parts, "  •  ")
end

return M
