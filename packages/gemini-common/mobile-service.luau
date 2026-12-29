--!nonstrict
-- Follows the modem for the icon and the panel, and does what the panel asks. It publishes "modem":
--   { view = "hidden" | "off" | "starting" | "stopping" | "silent" | "flight" | "on" | "idle" | "pin" | "puk" | "no-sim" | "failed" | "crashed" | "stopped",
--     on, canSwitch, busy, experimental, signal, operator, technology, roaming, searching, tries, needsRestart, error }
-- There is one off, and it is complete: ModemManager switches the radio off, so that the modem leaves the
-- network properly, and then the systemd service that is the modem's power stops. The power goes also when
-- the radio doesn't answer. Coming back takes the modem about 20 seconds. After a crash a modem may need a
-- restart of the device: its service leaves the file that CRASHED in modem.conf names.
-- Nothing is polled: dbus-monitor reports changes, and only then the state is read. It neither
-- starts ModemManager nor needs rights. IMEI and SIM numbers are never kept, shown or logged.
-- With BACKEND=data in modem.conf (the Gemini 4G) there is no ModemManager: the modem's own service
-- keeps its state in the file STATE names, read every few seconds, and SWITCH, through sudo, switches
-- mobile data on and off. It has no flight mode and no PIN; SETTINGS opens the page that chooses the
-- connection.

local CONF = "/usr/share/gemini/modem.conf"
local MM = "org.freedesktop.ModemManager1"
local MODEM = MM .. ".Modem"
local GPP = MODEM .. ".Modem3gpp"
-- No modem in ModemManager this long after its power came on: say so.
local PATIENCE_MS = 90000
local SETTLE_MS = 250
-- After a right PIN ModemManager still reports the lock for a moment.
local UNLOCK_MS = 15000
-- The radio goes off within a second or two. After this long the power is cut anyway.
local RADIO_OFF_MS = 10000
local NEVER_MS = 86400000

-- MMModemState, MMModemPowerState, MMModemLock, MMModemStateFailedReason, MMModem3gppRegistrationState.
local FAILED, LOCKED, DISABLED, ENABLING, ENABLED, REGISTERED = -1, 2, 3, 5, 6, 8
local RADIO_LOW, RADIO_ON = 2, 3
local LOCK_PIN, LOCK_PUK = 2, 4
local NO_SIM = 2
local ROAMING = { [5] = true, [7] = true, [10] = true }

local conf = nil
local unit = "inactive"
local modem = nil
local wanted = nil -- true or false while a switch is under way
local asked = nil -- what ModemManager was asked for last: "low", "on" or "enable"
local answered = false -- and whether it has said yes; for "low", whether it said anything
local powering = false -- while systemctl runs
local stopping = false
local wasPowered = false
local seen = false -- whether ModemManager reported the modem since its power came on
local crash = nil -- "crashed" or "stopped" once the modem went off without being asked to
local unlockingUntil = 0
local startedMs = nil
local failure = nil
local shown = nil -- whether the network was on when that was last shown
local reading, again = false, false

local function readConf()
  local text = noctalia.fileExists(CONF) and noctalia.readFile(CONF)
  if not text then
    return nil
  end
  local out = {}
  for key, value in string.gmatch("\n" .. text, "\n([%u_]+)=([^\n]*)") do
    out[key] = value
  end
  if out.BACKEND == "data" then
    return if out.STATE and out.SWITCH then out else nil
  end
  return if out.UNIT and string.match(out.UNIT, "^[%w@_.-]+%.service$") then out else nil
end

-- The data backend ---------------------------------------------------------------------------------

local DATA_VIEW = { off = "off", connecting = "starting", connected = "on", failed = "failed", ["no-sim"] = "no-sim", choose = "choose" }
local DATA_POLL_MS = 2000
local data = nil -- what STATE holds

local function dataPublish()
  local out = { view = "off", on = false, canSwitch = true, busy = wanted ~= nil, signal = 0, error = failure, backend = "data" }
  out.experimental = conf.EXPERIMENTAL == "yes"
  out.settings = conf.SETTINGS ~= nil
  local view = data and DATA_VIEW[data.state]
  if view then
    out.view, out.on = view, view ~= "off"
    if type(data.operator) == "string" and data.operator ~= "" then
      out.operator = data.operator
    end
    if view == "on" and type(data.bars) == "number" then
      out.signal = math.clamp(math.floor(data.bars), 0, 5) * 20
    end
    if view == "failed" and out.error == nil and type(data.reason) == "string" and data.reason ~= "" then
      out.error = "data." .. data.reason
    end
  end
  if wanted ~= nil then
    out.on = wanted
    if wanted then
      out.view = "starting"
    end
  end
  noctalia.state.set("modem", out)
end

local function dataRead()
  local text = noctalia.fileExists(conf.STATE) and noctalia.readFile(conf.STATE)
  local ok, value = pcall(noctalia.json.decode, text or "")
  data = if text and ok and type(value) == "table" then value else nil
end

-- The answer of SWITCH: one line of JSON, {result, reason}, also when it did not work.
local function dataSwitched(result)
  wanted = nil
  local ok, reply = pcall(noctalia.json.decode, result.stdout or "")
  if ok and type(reply) == "table" and reply.result == "failed" and type(reply.reason) == "string" then
    failure = "data." .. reply.reason
  elseif result.exitCode ~= 0 then
    failure = noctalia.string.trim(string.gsub(result.stderr or "", "%s+", " "))
    if failure == "" then
      failure = if result.timedOut then "timeout" else tostring(result.exitCode)
    end
  end
  dataRead()
  dataPublish()
end

local function dataSwitch(on)
  failure, wanted = nil, on
  dataPublish()
  noctalia.runAsync({ "sudo", "-n", conf.SWITCH, if on then "on" else "off" }, dataSwitched, 210000) -- the modem may have to start first
end

local function dataSettings()
  -- Without a callback: with one, Noctalia ends the command after a while.
  if not noctalia.runAsync({ "foot", "--app-id=" .. conf.SETTINGS, "gemini", "modem", "setup" }) then
    failure = "settings"
    dataPublish()
  end
end

local function powered()
  return unit == "active" or unit == "activating" or unit == "reloading"
end

local function technology(bits)
  local function has(mask)
    return bit32.band(bits, mask) ~= 0
  end
  if has(0x8000) then
    return "5G"
  elseif has(0x34000) then
    return "LTE"
  elseif has(0x3E0) then
    return "3G"
  elseif has(0x1E) then
    return "2G"
  end
  return nil
end

local function needsRestart()
  return conf.CRASHED ~= nil and noctalia.fileExists(conf.CRASHED)
end

local function publish()
  if conf and conf.BACKEND == "data" then
    dataPublish()
    return
  end
  local out = { view = "hidden", on = false, canSwitch = false, busy = wanted ~= nil, signal = 0, error = failure }
  if conf == nil then
    noctalia.state.set("modem", out)
    return
  end
  out.experimental = conf.EXPERIMENTAL == "yes"
  if not powered() then
    out.needsRestart = needsRestart()
    out.view = crash or if out.needsRestart then "stopped" else "off"
    out.canSwitch = not out.needsRestart
    if wanted == true then
      out.view, out.on = "starting", true
    end
  elseif modem == nil then
    out.on = wanted ~= false
    out.view = if startedMs and noctalia.nowMs() - startedMs >= PATIENCE_MS then "silent" else "starting"
    -- One that doesn't answer can still be switched off.
    out.canSwitch = out.view == "silent"
  else
    local state = modem.state
    out.signal = modem.signal
    out.operator = modem.operator
    out.technology = modem.technology
    out.roaming = modem.roaming
    out.tries = modem.tries
    out.noSim = state == FAILED and modem.reason == NO_SIM
    out.on, out.canSwitch = not modem.radioOff, true
    if state == LOCKED then
      out.view = if modem.lock == LOCK_PIN then "pin" elseif modem.lock == LOCK_PUK then "puk" else "failed"
      -- ModemManager refuses to switch the radio of a locked modem on.
      out.canSwitch = out.on
    elseif modem.radioOff then
      out.view = "flight"
    elseif state == FAILED then
      out.view = if out.noSim then "no-sim" else "failed"
    elseif state >= ENABLING then
      out.view = "on"
      out.searching = state < REGISTERED
    else
      out.view = "idle"
    end
    if wanted == true and state ~= LOCKED then
      out.view, out.on = "starting", true
    end
  end
  if powered() and wanted == false then
    -- As the person set it; if it fails, the switch goes back.
    out.view, out.on = "stopping", false
  end
  noctalia.state.set("modem", out)
end

local function call(path, interface, method, ...)
  return { "busctl", "--system", "--auto-start=no", "--timeout=50", "call", MM, path, interface, method, ... }
end

local refresh

-- The reason, as the program gave it, in one line.
local function finished(result)
  if result.exitCode ~= 0 then
    failure = noctalia.string.trim(string.gsub(result.stderr or "", "%s+", " "))
    if failure == "" then
      failure = if result.timedOut then "timeout" else tostring(result.exitCode)
    end
    wanted = nil
  end
  refresh()
end

local ASK = {
  low = { "SetPowerState", "u", tostring(RADIO_LOW) },
  on = { "SetPowerState", "u", tostring(RADIO_ON) },
  enable = { "Enable", "b", "true" },
}

local function askModem(what)
  asked, answered = what, false
  noctalia.runAsync(call(modem.path, MODEM, table.unpack(ASK[what])), function(result)
    if what == "low" then
      if result.exitCode ~= 0 then
        noctalia.log("the radio did not go off by itself; the power goes now")
      end
      answered = true
      refresh()
    else
      answered = result.exitCode == 0
      finished(result)
    end
  end, if what == "low" then RADIO_OFF_MS else 60000)
end

-- One modem out of ModemManager's answer: only what is shown.
local function parse(text)
  local ok, reply = pcall(noctalia.json.decode, text)
  local objects = ok and type(reply) == "table" and type(reply.data) == "table" and reply.data[1]
  if type(objects) ~= "table" then
    return nil
  end
  for path, interfaces in pairs(objects) do
    local props = interfaces[MODEM]
    if props then
      local function get(from, name, default)
        local entry = from and from[name]
        return if entry ~= nil and entry.data ~= nil then entry.data else default
      end
      local lock = get(props, "UnlockRequired", 0)
      local retries = get(props, "UnlockRetries", {})
      return {
        path = path,
        sim = get(props, "Sim", "/"),
        state = get(props, "State", 0),
        -- 1 is off and 2 low; 0, unknown, is not taken for off.
        radioOff = get(props, "PowerState", 0) == 1 or get(props, "PowerState", 0) == RADIO_LOW,
        reason = get(props, "StateFailedReason", 0),
        lock = lock,
        tries = retries[tostring(lock)] or retries[lock],
        signal = get(props, "SignalQuality", { 0 })[1] or 0,
        technology = technology(get(props, "AccessTechnologies", 0)),
        operator = get(interfaces[GPP], "OperatorName", ""),
        roaming = ROAMING[get(interfaces[GPP], "RegistrationState", 0)] == true,
      }
    end
  end
  return nil
end

-- An error that is no longer true.
local function outdated()
  if not powered() then
    return failure ~= "start"
  end
  return modem ~= nil
    and (
      failure == "still-off" and modem.state >= ENABLED
      or failure == "pin" and modem.state ~= LOCKED
    )
end

-- The switch may be a tile or a key, with no room for a reason. The panel says it itself, and a
-- notification would cover it.
local function crashed(how)
  crash, wasPowered, wanted, failure = how, false, nil, nil
  noctalia.log(`the modem went off by itself: {how}`)
  if not noctalia.state.get("panel-open") then
    noctalia.notifyError(noctalia.tr("title"), noctalia.tr("state." .. how))
  end
end

local setPower

-- What a new state means for a switch that is under way.
local function settle()
  if powered() and not stopping then
    wasPowered = true
    seen = seen or modem ~= nil
  end
  if not powered() then
    modem, startedMs = nil, nil
    if not powering and wasPowered then
      -- It started, and nobody asked it to stop: the modem failed.
      crashed(if seen then "stopped" else "crashed")
    elseif not powering then
      if wanted == true and failure == nil then
        if needsRestart() then
          crashed("crashed")
        else
          failure = "start"
        end
      end
      wanted = nil
    end
  elseif modem == nil then
    startedMs = startedMs or noctalia.nowMs()
    if noctalia.nowMs() - startedMs >= PATIENCE_MS then
      wanted = nil
    end
  else
    startedMs = nil
    local state = modem.state
    if wanted == false then
      if powering then
        return
      elseif modem.radioOff or answered then
        setPower(false)
      elseif asked == nil then
        askModem("low")
      end
    elseif wanted == true then
      if state == LOCKED then
        if noctalia.nowMs() >= unlockingUntil then
          wanted = nil
        end
      elseif state >= ENABLED then
        wanted = nil
      elseif modem.radioOff then
        if asked == nil and (state == FAILED or state == DISABLED) then
          askModem("on")
        elseif asked == "on" and answered then
          failure, wanted = "still-off", nil
        end
      elseif state == FAILED then
        wanted = nil
      elseif state == DISABLED then
        if asked ~= "enable" then
          askModem("enable")
        elseif answered then
          failure, wanted = "still-off", nil
        end
      end
    end
  end
end

-- A short word on the screen, as Noctalia shows for Wi-Fi and Bluetooth.
local function show()
  local modem = noctalia.state.get("modem")
  if modem.busy or modem.on == shown then
    return
  end
  if shown ~= nil and crash == nil then
    noctalia.osd.show(
      if modem.on then "cell-signal-5" else "cell-signal-off",
      noctalia.tr(if modem.on then "osd.on" else "osd.off"),
      { inactive = not modem.on }
    )
  end
  shown = modem.on
end

refresh = function()
  if reading then
    again = true
    return
  end
  reading = true
  local function done()
    reading = false
    settle()
    if wanted == nil and failure and outdated() then
      failure = nil
    end
    publish()
    show()
    -- While something is awaited, look once more when the patience is over.
    local due = if not powered()
      then 0
      elseif modem == nil and startedMs then startedMs + PATIENCE_MS
      elseif wanted and modem and modem.state == LOCKED then unlockingUntil
      else 0
    local left = due - noctalia.nowMs()
    noctalia.setUpdateInterval(if left > 0 then left + 100 else NEVER_MS)
    if again then
      again = false
      refresh()
    end
  end
  noctalia.runAsync({ "systemctl", "is-active", conf.UNIT }, function(result)
    unit = string.match(result.stdout or "", "%a+") or "unknown"
    if not powered() then
      done()
      return
    end
    local get = call("/org/freedesktop/ModemManager1", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects")
    table.insert(get, 2, "--json=short")
    noctalia.runAsync(get, function(reply)
      modem = if reply.exitCode == 0 then parse(reply.stdout) else nil
      done()
    end)
  end)
end

function update()
  if conf and conf.BACKEND == "data" then
    dataRead()
    if wanted == nil and failure and data and data.state ~= "failed" then
      failure = nil
    end
    dataPublish()
    show()
  elseif conf then
    refresh()
  end
end

setPower = function(on)
  local verb = if on then "start" else "stop"
  powering, stopping, wasPowered = true, not on, false
  if on then
    seen, crash = false, nil
  end
  noctalia.runAsync({ "systemctl", "--no-ask-password", verb, conf.UNIT }, function(result)
    powering, stopping = false, false
    finished(result)
    if not on and result.exitCode ~= 0 then
      noctalia.log(`the modem did not stop: {failure}`)
      failure = "still-on"
    end
  end, 60000)
end

local function switch(on)
  if conf.BACKEND == "data" then
    dataSwitch(on)
    return
  end
  failure, wanted, asked, answered = nil, on, nil, false
  if on and not powered() or not on and modem == nil then
    setPower(on)
    publish()
  else
    refresh()
  end
end

noctalia.state.watch("request", function(request)
  if conf == nil or type(request) ~= "table" then
    return
  end
  if request.what == "on" or request.what == "off" then
    if wanted == nil and noctalia.state.get("modem").canSwitch then
      switch(request.what == "on")
    end
  elseif request.what == "settings" and conf.BACKEND == "data" and conf.SETTINGS then
    dataSettings()
  elseif conf.BACKEND == "data" then
    return
  elseif request.what == "pin" and modem and modem.state == LOCKED and modem.sim ~= "/" then
    if string.match(request.pin or "", "^%d%d%d%d%d?%d?%d?%d?$") then
      failure, wanted, asked = nil, true, nil
      unlockingUntil = noctalia.nowMs() + UNLOCK_MS
      publish()
      -- The PIN passes on the command line, for the moment the call takes; it is stored nowhere.
      noctalia.runAsync(call(modem.sim, MM .. ".Sim", "SendPin", "s", request.pin), function(result)
        if result.exitCode ~= 0 then
          result.stderr = "pin"
        end
        finished(result)
      end, 60000)
    end
  end
end)

-- The key with the plane on it (Fn+F): noctalia msg plugin gemini/mobile:modem all toggle
function onIpc(event)
  local modem = noctalia.state.get("modem")
  if event ~= "toggle" or conf == nil or wanted == false then
    return
  elseif wanted then
    noctalia.osd.show("cell-signal-1", noctalia.tr("osd.starting"))
    return
  elseif not modem.canSwitch then
    -- It says why nothing happens.
    noctalia.osd.show("cell-signal-off", noctalia.tr("state." .. modem.view), { inactive = true })
    return
  end
  if not modem.on then
    noctalia.osd.show("cell-signal-1", noctalia.tr("osd.starting"))
  end
  switch(not modem.on)
end

function onResume()
  update()
end

noctalia.setUpdateInterval(NEVER_MS)
conf = readConf()
publish()
if conf and conf.BACKEND == "data" then
  dataRead()
  shown = data ~= nil and DATA_VIEW[data.state] ~= nil and data.state ~= "off"
  dataPublish()
  noctalia.setUpdateInterval(DATA_POLL_MS)
elseif conf then
  -- systemd's object path of the service: what isn't a letter or digit becomes _ and its hex code.
  local object = string.gsub(conf.UNIT, "[^%w]", function(c)
    return string.format("_%02x", string.byte(c))
  end)
  local rules = {
    `type='signal',sender='{MM}'`,
    `type='signal',sender='org.freedesktop.DBus',member='NameOwnerChanged',arg0='{MM}'`,
    `type='signal',sender='org.freedesktop.systemd1',path='/org/freedesktop/systemd1/unit/{object}'`,
  }
  noctalia.runStream(`exec dbus-monitor --system --profile "{table.concat(rules, '" "')}" 2>/dev/null`, function(line)
    if string.match(line, "^sig") then
      -- Changes come in bursts: read once, shortly after.
      noctalia.setUpdateInterval(SETTLE_MS)
    end
  end)
  refresh()
end
