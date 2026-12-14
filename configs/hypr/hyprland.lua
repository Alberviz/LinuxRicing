local home   = os.getenv("HOME")
local hypr   = home .. "/.config/hypr"
package.path = package.path .. ";" .. home .. "/.config/caelestia/?.lua"

-- Create a file if it doesn't exist, optionally with initial content
local function maybe_create(file, content)
    local f = io.open(file)

    if f then
        f:close()
        return
    end

    f = io.open(file, "w")
    if f then
        if content then f:write(content) end
        f:close()
    end
end

-- Copy src to dst, but only if dst doesn't already exist
local function maybe_copy(src, dst)
    local out = io.open(dst)
    if out then
        out:close()
        return
    end

    local input = io.open(src, "r")
    if not input then return end

    out = io.open(dst, "w")
    if out then
        out:write(input:read("*a"))
        out:close()
    end
    input:close()
end

-- Maybe set current colours to defaults
maybe_copy(hypr .. "/scheme/default.lua", hypr .. "/scheme/current.lua")

-- User variables
maybe_create(home .. "/.config/caelestia/hypr-vars.lua", "return {}\n")
local overrides = require("hypr-vars")
if type(overrides) == "table" then
    local vars = require("variables")
    for k, v in pairs(overrides) do
        vars[k] = v
    end
end

-- Monitor conf
hl.monitor({
    output   = "DP-2",
    mode     = "1920x1080@165",
    position = "auto",
    scale    = 1,
})

-- La tele del salón (este monitor exacto, por su descripción): siempre ENCIMA del portátil,
-- así lo que ve el portátil en Elysium es la continuación del planeta de la tele.
-- (Si se configura distinto desde el diálogo de proyectar, display-mode respeta lo de
-- ~/.config/caelestia/monitor-layout.json.)
hl.monitor({
    output   = "desc:Samsung Electric Company SyncMaster H1AK500000",
    mode     = "preferred",
    position = "0x-1080",
    scale    = 1,
})

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

-- Configs
require("hyprland.env")
require("hyprland.general")
require("hyprland.input")
require("hyprland.misc")
require("hyprland.animations")
require("hyprland.decoration")
require("hyprland.group")
require("hyprland.execs")
require("hyprland.rules")
require("hyprland.gestures")
require("hyprland.keybinds")

-- User configs
maybe_create(home .. "/.config/caelestia/hypr-user.lua")
require("hypr-user")

-- Modo ahorro en batería: docs/BATERIA.md (Pantalla)
local ahorro = io.open((os.getenv("XDG_RUNTIME_DIR") or "") .. "/caelestia-power/active")
if ahorro then
    ahorro:close()
    hl.monitor({ output = "eDP-2", mode = "1920x1080@60" })
end
