--!nonstrict
-- The bar icon: signal bars, or a struck-out one while the mobile network is off. A click opens the panel.

local look = require("./look.luau")

noctalia.state.watch("modem", function(modem)
  render(modem)
end)

function render(modem)
  local shown = modem ~= nil and modem.view ~= "hidden"
  barWidget.setVisible(shown)
  if not shown then
    return
  end
  barWidget.setGlyph(look.glyph(modem))
  local rows = { { noctalia.tr("title"), look.status(modem) } }
  local detail = look.detail(modem)
  if detail ~= "" then
    table.insert(rows, { noctalia.tr("signal"), detail })
  end
  barWidget.setTooltip(rows)
end

function onClick()
  noctalia.togglePanel("gemini/mobile:panel")
end

render(noctalia.state.get("modem"))
