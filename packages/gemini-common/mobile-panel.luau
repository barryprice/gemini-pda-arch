--!nonstrict
-- The control centre's Mobile tab: the switch, what the modem says, the SIM's PIN when it asks for one,
-- and the modem's power while its radio is off. A switch that could do nothing is greyed out. On the
-- Gemini 4G (the data backend) a button opens the page that chooses the connection instead.

local look = require("./look.luau")

local CAN_POWER_OFF = { flight = true, idle = true, pin = true, puk = true, silent = true, failed = true, ["no-sim"] = true }
local HAS_HINT = { on = true, puk = true, crashed = true, stopped = true }
local KNOWN_ERRORS = { pin = true, start = true, ["still-on"] = true, ["still-off"] = true, settings = true }
local DATA_ERRORS = { ["no-sim"] = true, ["no-modem"] = true, pin = true, ["no-signal"] = true, modem = true, config = true, changed = true, interrupted = true }

-- As Noctalia draws its own cards.
local BORDER = if noctalia.getSetting("shell.card_borders") == false then nil else "outline_variant"

local pin = ""
local entries = 0

local function ask(request)
  -- A new number each time, or asking for the same thing twice would be no change.
  request.at = noctalia.nowMs()
  noctalia.state.set("request", request)
end

local function text(key, subst)
  return ui.label({
    key = key,
    text = if subst then noctalia.tr(key, subst) else noctalia.tr(key),
    fontSize = 12,
    color = "on_surface_variant",
    maxLines = 4,
  })
end

local function card(children)
  return ui.column({ gap = 8, padding = 12, radius = 12, fill = "surface_container", border = BORDER }, children)
end

local function sendPin()
  if #pin >= 4 then
    ask({ what = "pin", pin = pin })
    pin = ""
    entries += 1
  end
end

local function render()
  local modem = noctalia.state.get("modem")
  if modem == nil or modem.view == "hidden" then
    panel.render(ui.column({}, { text("state.none") }))
    return
  end
  local view = modem.view
  local rows = {
    ui.row({ key = "head", align = "center", gap = 8, minHeight = 32 }, {
      ui.label({ text = noctalia.tr("title"), fontWeight = "bold", flexGrow = 1 }),
      ui.toggle({
        checked = modem.on,
        enabled = modem.canSwitch and not modem.busy,
        onChange = function(value)
          ask({ what = if value == "true" then "on" else "off" })
        end,
      }),
    }),
    ui.row({ key = "state", align = "center", gap = 8, paddingH = 12, paddingV = 8, minHeight = 44, radius = 8, fill = "surface" }, {
      ui.glyph({ name = look.glyph(modem), size = 16 }),
      ui.label({ text = look.status(modem), flexGrow = 1, maxLines = 1 }),
      ui.label({ text = look.detail(modem), fontSize = 12, color = "on_surface_variant" }),
    }),
  }

  if view == "pin" and not modem.busy then
    table.insert(
      rows,
      ui.row({ key = "pin", align = "center", gap = 8 }, {
        ui.input({
          key = "pin-" .. entries,
          placeholder = noctalia.tr("pin.placeholder"),
          password = true,
          focus = true,
          flexGrow = 1,
          onChange = function(value)
            pin = value
          end,
          onSubmit = sendPin,
        }),
        ui.button({ text = noctalia.tr("pin.send"), variant = "primary", onClick = sendPin }),
      })
    )
    if modem.tries then
      table.insert(rows, text("pin.tries", { count = modem.tries }))
    end
  end

  if view == "choose" then
    table.insert(rows, text("hint.choose"))
  end
  if HAS_HINT[view] and not (view == "on" and modem.backend == "data") then
    local again = if (view == "crashed" or view == "stopped") and modem.needsRestart then ".restart" else ""
    table.insert(rows, text("hint." .. view .. again))
  end
  if modem.experimental then
    table.insert(rows, text("hint.experimental"))
  end
  if modem.error then
    local reason = string.match(modem.error, "^data%.(.+)$")
    local known = KNOWN_ERRORS[modem.error] or reason ~= nil and DATA_ERRORS[reason]
    table.insert(
      rows,
      ui.label({
        key = "error",
        text = if known
          then noctalia.tr("error." .. modem.error)
          else noctalia.tr("error.other", { reason = reason or modem.error }),
        fontSize = 12,
        color = "error",
        maxLines = 4,
      })
    )
  end
  if modem.settings then
    table.insert(
      rows,
      ui.button({
        key = "settings",
        text = noctalia.tr("settings"),
        variant = if view == "choose" then "primary" else "outline",
        controlSize = "sm",
        onClick = function()
          ask({ what = "settings" })
        end,
      })
    )
  end
  if modem.backend ~= "data" and (CAN_POWER_OFF[view] or modem.error == "still-on") and not modem.busy then
    table.insert(
      rows,
      ui.button({
        key = "power",
        text = noctalia.tr("power-off"),
        variant = "outline",
        controlSize = "sm",
        onClick = function()
          ask({ what = "power-off" })
        end,
      })
    )
  end

  panel.render(ui.scroll({ flexGrow = 1, gap = 12 }, { card(rows) }))
end

function onOpen()
  pin = ""
  entries += 1
  noctalia.state.set("panel-open", true)
  render()
end

function onClose()
  noctalia.state.set("panel-open", false)
end

noctalia.state.watch("modem", render)
