--!nonstrict
-- Control-centre tile: lit while the light is on; a click switches it (gemini torch switch).

local FILE = "/sys/class/leds/white:flash/brightness"
local busy = false

local function level()
  return tonumber(string.match(noctalia.readFile(FILE) or "", "%d+") or "")
end

local function render()
  local now = level()
  shortcut.setLabel(noctalia.tr("torch"))
  shortcut.setIcon("bulb", "bulb-off")
  shortcut.setActive(now ~= nil and now > 0)
  shortcut.setEnabled(now ~= nil and not busy)
end

function update()
  noctalia.setUpdateInterval(2000)
  render()
end

function onClick()
  local now = level()
  if busy or now == nil then
    return
  end
  busy = true
  render()
  noctalia.runAsync({ "gemini", "torch", "switch", if now > 0 then "off" else "on" }, function(result)
    busy = false
    if result.exitCode ~= 0 then
      noctalia.notify(noctalia.tr("torch"), `{noctalia.tr("failed")}: {result.stderr or ""}`)
    end
    render()
  end)
end

render()
