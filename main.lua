--[[
KoTheme — cosmetic patches for KOReader's built-in widgets.

Monkey-patches Notification, InfoMessage, and Button at startup to produce
a cleaner, more spacious look: rounded notifications, more padding in popups,
thinner borders, and subtle button rounding.

Toggle via More tools → KoTheme (takes effect on next widget creation).
]]

local DataStorage     = require("datastorage")
local Device          = require("device")
local Font            = require("ui/font")
local LuaSettings     = require("luasettings")
local Size            = require("ui/size")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local _               = require("gettext")
local Screen          = Device.screen

local KoTheme = WidgetContainer:extend{
    name        = "kotheme",
    is_doc_only = false,
}

local _applied = false
local _enabled = true

function KoTheme:init()
    self.settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/kotheme.lua")
    _enabled = self.settings:nilOrTrue("enabled")

    if not _applied then
        _patch_notification()
        _patch_infomessage()
        _patch_button()
        _applied = true
    end
    if _enabled then _patch_highlight_rect() end

    if self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end
end

function KoTheme:addToMainMenu(menu_items)
    menu_items.kotheme = {
        text_func = function()
            return _enabled
                and _("KoTheme: enabled")
                or  _("KoTheme: disabled")
        end,
        sorting_hint = "more_tools",
        keep_menu_open = true,
        callback = function()
            _enabled = not _enabled
            self.settings:saveSetting("enabled", _enabled)
            self.settings:flush()
        end,
    }
end

function KoTheme:onFlushSettings()
    if self.settings then self.settings:flush() end
end

----------------------------------------------------------------------
-- Highlight rect — rounded corners + concave side bow (native invert highlights)
----------------------------------------------------------------------

local _hl_patched = false
local _patch_highlight_rect  -- forward declaration so onReaderReady can close over it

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
        if drawer == "lighten" or drawer == "invert" then
            local x, y, w, h = rect.x, rect.y, rect.w, rect.h
            local pct = G_reader_settings:readSetting("highlight_height_pct")
            if pct ~= nil then
                h = math.floor(h * pct / 100)
                y = y + math.ceil((rect.h - h) / 2)
            end
            local ok = pcall(function()
                local px, pw = x - HL_PAD, w + 2 * HL_PAD
                if drawer == "lighten" then
                    local lf = self.highlight.lighten_factor
                    if not color then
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
    if _enabled then _patch_highlight_rect() end
end

----------------------------------------------------------------------
-- Notification — rounded corners, more padding, readable font
----------------------------------------------------------------------

function _patch_notification()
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
    end
end

----------------------------------------------------------------------
-- InfoMessage — more breathing room, thinner border
----------------------------------------------------------------------

function _patch_infomessage()
    local InfoMessage = require("ui/widget/infomessage")
    local _orig = InfoMessage.init

    InfoMessage.init = function(self)
        _orig(self)
        if not _enabled then return end
        -- movable[1] is the outer FrameContainer
        local frame = self.movable and self.movable[1]
        if frame then
            frame.padding    = Screen:scaleBySize(10)
            frame.bordersize = Size.border.thin
        end
    end
end

----------------------------------------------------------------------
-- Button — more padding, thinner border, subtle rounding
--
-- Uses Size.radius.default (2) instead of .button (7) so that the
-- highlight feedback code (which checks radius == Size.radius.button)
-- falls through to the safe invert path.
----------------------------------------------------------------------

function _patch_button()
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
    end
end

return KoTheme
