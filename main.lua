--[[
KoTheme — cosmetic patches for KOReader's built-in widgets + reading palettes.

Two independent layers:

1. Widget geometry (the original KoTheme): rounded notifications, more padding,
   thinner borders, subtle button rounding, pillow-shaped highlight rects.
   Toggle: More tools → KoTheme → "Styl widgetów". Setting key `enabled`.

2. Reading palettes (LCD/OLED-friendly colour): a warm page filter + accent
   highlights + (light palettes) chrome tinting, driven by palettes.lua.
   Pick: More tools → KoTheme → "Kolorystyka czytania". Setting key `variant`.

   Palette mechanisms (see palettes.lua):
     multiply  light — multiply the page by the cream bg (white→cream, ink dark).
     invert    dark  — invert page (white↔black) then warm the ink; grafit lifts
                       the black floor. If KOReader night mode is already ON we
                       skip our invert (it already inverted) and only warm-tint,
                       so page + UI stay consistent with no double-invert.

   Dark chrome (menus/popups) is intentionally left to KOReader's own night mode
   — recolouring every grayscale widget's text is not something a plugin can do
   safely, but night mode already does it correctly. Light palettes tint the
   chrome frames directly (dark ink on cream stays readable).

NOTE: the page filter runs every ReaderView paint — cheap on LCD/OLED, wasteful
on e-ink. It is opt-in per variant, off by default.
]]

local DataStorage     = require("datastorage")
local Device          = require("device")
local Font            = require("ui/font")
local LuaSettings     = require("luasettings")
local logger          = require("logger")
local Size            = require("ui/size")
local UIManager       = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Palettes        = require("palettes")
local _               = require("gettext")
local Screen          = Device.screen

local KoTheme = WidgetContainer:extend{
    name        = "kotheme",
    is_doc_only = false,
}

local _applied = false
local _enabled = true       -- widget geometry layer
local _variant = nil        -- active reading palette name, or nil = off

local _patch_highlight_rect  -- hoisted forward decls
local _patch_readerview_filter
local _patch_notification
local _patch_infomessage
local _patch_button

----------------------------------------------------------------------
-- Colour helpers — build Blitbuffer colours from palettes.lua {r,g,b}.
-- Blitbuffer must be required lazily (after the FFI is up).
----------------------------------------------------------------------

local function col24(t)
    local Blitbuffer = require("ffi/blitbuffer")
    return Blitbuffer.ColorRGB24(t[1], t[2], t[3])
end

local function col32(t)
    local Blitbuffer = require("ffi/blitbuffer")
    return Blitbuffer.ColorRGB32(t[1], t[2], t[3], t[4] or 0xFF)
end

local function active_pal()
    return _variant and Palettes.get(_variant) or nil
end

function KoTheme:init()
    self.settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/kotheme.lua")
    _enabled = self.settings:nilOrTrue("enabled")
    _variant = self.settings:readSetting("variant")   -- nil = off
    if _variant and not Palettes.get(_variant) then _variant = nil end

    if not _applied then
        _patch_notification()
        _patch_infomessage()
        _patch_button()
        _applied = true
    end
    _patch_highlight_rect()   -- installed once; wrapper honours _enabled at call time
    _patch_readerview_filter()

    if self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end
end

----------------------------------------------------------------------
-- Menu
----------------------------------------------------------------------

function KoTheme:_variant_menu()
    local items = {
        {
            text = _("Wyłączona (domyślna szarość)"),
            radio = true,
            checked_func = function() return _variant == nil end,
            callback = function() self:_set_variant(nil) end,
        },
    }
    for _, name in ipairs(Palettes.order) do
        local def = Palettes.get(name)
        table.insert(items, {
            text = def.label .. (def.dark and _("  (ciemny — sparuj z Trybem nocnym)") or ""),
            radio = true,
            checked_func = function() return _variant == name end,
            callback = function() self:_set_variant(name) end,
        })
    end
    return items
end

function KoTheme:_set_variant(name)
    _variant = name
    self.settings:saveSetting("variant", name)
    self.settings:flush()
    UIManager:setDirty("all", "full")   -- repaint everything with the new filter
end

function KoTheme:addToMainMenu(menu_items)
    menu_items.kotheme = {
        text = _("KoTheme"),
        sorting_hint = "more_tools",
        sub_item_table = {
            {
                text_func = function()
                    return _enabled and _("Styl widgetów: włączony")
                                     or  _("Styl widgetów: wyłączony")
                end,
                keep_menu_open = true,
                callback = function()
                    _enabled = not _enabled
                    self.settings:saveSetting("enabled", _enabled)
                    self.settings:flush()
                    -- Wrapper already honours _enabled at call time, so the
                    -- next repaint reverts to (or restores) styled highlights
                    -- with no restart. Force a repaint so it shows immediately.
                    UIManager:setDirty("all", "ui")
                end,
            },
            {
                text_func = function()
                    local pal = active_pal()
                    return pal and (_("Kolorystyka: ") .. pal.label)
                               or  _("Kolorystyka: wyłączona")
                end,
                sub_item_table_func = function() return self:_variant_menu() end,
            },
        },
    }
end

function KoTheme:onFlushSettings()
    if self.settings then self.settings:flush() end
end

----------------------------------------------------------------------
-- Reading-page colour filter (all variants) — patch ReaderView.paintTo
----------------------------------------------------------------------

local _rv_patched = false

_patch_readerview_filter = function()
    if _rv_patched then return end
    local ok, ReaderView = pcall(require, "apps/reader/modules/readerview")
    if not ok or not ReaderView then return end
    local _orig = ReaderView.paintTo

    ReaderView.paintTo = function(self, bb, x, y)
        _orig(self, bb, x, y)
        local pal = active_pal()
        if not pal then return end
        local dimen = self.dimen
        if not dimen then return end
        pcall(function()
            local px, py, pw, ph = dimen.x, dimen.y, dimen.w, dimen.h
            if pal.kind == "multiply" then
                -- Light: white page → cream, dark ink stays dark.
                bb:multiplyRectRGB(px, py, pw, ph, col24(pal.page_bg))
            else
                -- Dark: invert to light-on-dark unless KOReader already did.
                local night = G_reader_settings and G_reader_settings:isTrue("night_mode")
                if not night then
                    bb:invertRect(px, py, pw, ph)
                end
                -- Warm the (now light) ink; black bg is unaffected by multiply.
                bb:multiplyRectRGB(px, py, pw, ph, col24(pal.page_fg))
                -- Lift pure black to graphite (only meaningful when we inverted).
                if pal.lift and not night then
                    bb:blendRectRGB32(px, py, pw, ph, col32(pal.lift))
                end
            end
        end)
    end
    _rv_patched = true
end

----------------------------------------------------------------------
-- Highlight rect — pillow shape (geometry) + palette accent (colour)
----------------------------------------------------------------------

local _hl_patched = false

_patch_highlight_rect = function()
    if _hl_patched then return end
    local ok, ReaderView = pcall(require, "apps/reader/modules/readerview")
    if not ok or not ReaderView then return end
    local Blitbuffer = require("ffi/blitbuffer")
    local _orig = ReaderView.drawHighlightRect
    local HL_RADIUS = 8
    local HL_BOW    = 3
    local HL_PAD    = 2  -- horizontal breathing room on each side

    -- Apply row_fn to each row of a pillow-shaped rect (rounded corners + outward bow).
    local function draw_rounded_rows(bb, x, y, w, h, row_fn)
        local r = math.min(HL_RADIUS, math.floor(w / 2), math.floor(h / 2))
        for i = 0, h - 1 do
            local ed = math.min(i, h - 1 - i)
            local clip = 0
            if ed < r then
                local dy = r - ed
                clip = r - math.floor(math.sqrt(r * r - dy * dy))
            end
            local bow = 0
            if h > 1 then
                local t = 2 * i / (h - 1) - 1
                bow = math.floor(HL_BOW * math.sqrt(math.max(0, 1 - t * t)) + 0.5)
            end
            local lx = x + clip - bow
            local rw = w - 2 * clip + 2 * bow
            if rw > 0 then
                row_fn(lx, y + i, rw)
            end
        end
    end

    ReaderView.drawHighlightRect = function(self, bb, _x, _y, rect, drawer, color, draw_note_mark)
        if not _enabled then
            -- Widget-style layer off → stock highlights, no restart needed.
            return _orig(self, bb, _x, _y, rect, drawer, color, draw_note_mark)
        end
        if drawer == "lighten" or drawer == "invert" then
            local x, y, w, h = rect.x, rect.y, rect.w, rect.h
            local pct = G_reader_settings:readSetting("highlight_height_pct")
            if pct ~= nil then
                h = math.floor(h * pct / 100)
                y = y + math.ceil((rect.h - h) / 2)
            end
            local pal = active_pal()
            local ok = pcall(function()
                local px, pw = x - HL_PAD, w + 2 * HL_PAD
                if drawer == "lighten" then
                    local lf = self.highlight.lighten_factor
                    if pal and not color then
                        -- Cohesive accent tint instead of the flat grey darken.
                        local acc = col24(pal.accent)
                        draw_rounded_rows(bb, px, y, pw, h, function(lx, ry, rw)
                            bb:multiplyRectRGB(lx, ry, rw, 1, acc)
                        end)
                    elseif not color then
                        draw_rounded_rows(bb, px, y, pw, h, function(lx, ry, rw)
                            bb:darkenRect(lx, ry, rw, 1, lf)
                        end)
                    elseif bb:getInverse() == 1 then
                        local c = Blitbuffer.ColorRGB32(color.r, color.g, color.b,
                                                        math.floor(0xFF * lf)):invert()
                        draw_rounded_rows(bb, px, y, pw, h, function(lx, ry, rw)
                            bb:blendRectRGB32(lx, ry, rw, 1, c)
                        end)
                    else
                        draw_rounded_rows(bb, px, y, pw, h, function(lx, ry, rw)
                            bb:multiplyRectRGB(lx, ry, rw, 1, color)
                        end)
                    end
                else  -- "invert"
                    draw_rounded_rows(bb, px, y, pw, h, function(lx, ry, rw)
                        bb:invertRect(lx, ry, rw, 1)
                    end)
                end
            end)
            if ok then
                -- note-mark only (drawer=nil skips rect drawing in _orig)
                _orig(self, bb, _x, _y, rect, nil, color, draw_note_mark)
            else
                -- fallback: let _orig draw normally if our code errored
                _orig(self, bb, _x, _y, rect, drawer, color, draw_note_mark)
            end
        else
            _orig(self, bb, _x, _y, rect, drawer, color, draw_note_mark)
        end
    end
    _hl_patched = true
end

function KoTheme:onReaderReady()
    _patch_highlight_rect()   -- install-once; wrapper honours _enabled at call time
    _patch_readerview_filter()
end

----------------------------------------------------------------------
-- Chrome tinting for light palettes — dark ink on cream stays readable.
-- (Dark palettes: chrome is left to KOReader night mode; see file header.)
----------------------------------------------------------------------

local function tint_frame(frame)
    local pal = active_pal()
    if not (frame and pal) or pal.dark then return end
    pcall(function()
        frame.background = col24(pal.ui_bg)
        frame.color      = col24(pal.border)
    end)
end

----------------------------------------------------------------------
-- Notification — rounded corners, more padding, readable font
----------------------------------------------------------------------

_patch_notification = function()
    local ok, err = pcall(function()
        local Notification = require("ui/widget/notification")
        local _orig = Notification.init

        Notification.init = function(self)
            if _enabled then
                self.padding = Screen:scaleBySize(8)
                self.margin  = Screen:scaleBySize(6)
                self.face    = Font:getFace("smallinfofont")
            end
            _orig(self)
            if _enabled and self.frame then
                self.frame.radius     = Size.radius.window
                self.frame.bordersize = Size.border.thin
            end
            if self.frame then tint_frame(self.frame) end
        end
    end)
    if not ok then
        logger.warn("KoTheme: Notification patch skipped:", err)
    end
end

----------------------------------------------------------------------
-- InfoMessage — more breathing room, thinner border
----------------------------------------------------------------------

_patch_infomessage = function()
    local ok, err = pcall(function()
        local InfoMessage = require("ui/widget/infomessage")
        local _orig = InfoMessage.init

        InfoMessage.init = function(self)
            _orig(self)
            -- movable[1] is the outer FrameContainer
            local frame = self.movable and self.movable[1]
            if _enabled and frame then
                frame.padding    = Screen:scaleBySize(10)
                frame.bordersize = Size.border.thin
            end
            if frame then tint_frame(frame) end
        end
    end)
    if not ok then
        logger.warn("KoTheme: InfoMessage patch skipped:", err)
    end
end

----------------------------------------------------------------------
-- Button — more padding, thinner border, subtle rounding
--
-- Uses Size.radius.default (2) instead of .button (7) so that the
-- highlight feedback code (which checks radius == Size.radius.button)
-- falls through to the safe invert path.
----------------------------------------------------------------------

_patch_button = function()
    local ok, err = pcall(function()
        local Button = require("ui/widget/button")
        local _orig = Button.init

        Button.init = function(self)
            if _enabled then
                if not rawget(self, "padding") then
                    self.padding = Screen:scaleBySize(4)
                end
                if not rawget(self, "bordersize") then
                    self.bordersize = Size.border.default
                end
            end
            _orig(self)
            if _enabled and self.frame and not self.frame.radius then
                self.frame.radius = Size.radius.default
            end
            if self.frame then tint_frame(self.frame) end
        end
    end)
    if not ok then
        logger.warn("KoTheme: Button patch skipped:", err)
    end
end

return KoTheme
