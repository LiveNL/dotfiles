-- Keep awake: a menu bar cup you click to keep the Mac awake, also with the lid closed.
-- On: an idle-sleep assertion (what `caffeinate -i` does) plus `pmset disablesleep 1`
-- for the closed lid. Off, quitting or reloading Hammerspoon undoes both.
-- `pmset disablesleep` runs through `sudo -n`; it needs this rule in /etc/sudoers.d:
--   <user> ALL=(root) NOPASSWD: /usr/bin/pmset disablesleep 1, /usr/bin/pmset disablesleep 0

local SETTING = "keepAwake.on"

-- Global so Lua does not garbage-collect it.
keepAwakeMenu = hs.menubar.new(true, "keepAwake")
local menu = keepAwakeMenu
local on = false

local function sleepDisabled()
  local out = hs.execute("/usr/bin/pmset -g")
  return out:match("SleepDisabled%s+1") ~= nil
end

local function setLidSleep(disabled)
  local _, ok = hs.execute("/usr/bin/sudo -n /usr/bin/pmset disablesleep " .. (disabled and "1" or "0"))
  if not ok then
    hs.alert.show("Keep awake: pmset disablesleep failed, check the sudoers rule")
  end
end

-- SF Symbols cup.and.saucer(.fill), rendered at 2x to icons/. As template images they take
-- the menu bar's own colour, like the system icons next to them: filled = on, outline = off.
local ICON_ON = hs.image.imageFromPath(hs.configdir .. "/icons/cup-on.png"):setSize({ w = 24, h = 18 })
local ICON_OFF = hs.image.imageFromPath(hs.configdir .. "/icons/cup-off.png"):setSize({ w = 24, h = 18 })

local function draw()
  menu:setIcon(on and ICON_ON or ICON_OFF, true)
  menu:setTooltip(on and "Keep awake: on, also with the lid closed" or "Keep awake: off")
end

local function apply(state)
  on = state
  hs.caffeinate.set("systemIdle", on, true)
  if sleepDisabled() ~= on then
    setLidSleep(on)
  end
  hs.settings.set(SETTING, on)
  draw()
end

-- Global, so a hotkey can flip it too.
function keepAwakeToggle() apply(not on) end
menu:setClickCallback(keepAwakeToggle)

-- Show the real state: another tool can leave `disablesleep` on behind our back.
local function resync()
  local lid = sleepDisabled()
  if lid ~= on then
    on = lid
    hs.caffeinate.set("systemIdle", on, true)
    hs.settings.set(SETTING, on)
    draw()
  end
end

keepAwakeTimer = hs.timer.doEvery(60, resync)

hs.shutdownCallback = function()
  hs.caffeinate.set("systemIdle", false)
  if sleepDisabled() then
    setLidSleep(false)
  end
end

apply(hs.settings.get(SETTING) == true or sleepDisabled())

hs.autoLaunch(true)

-- Only the cup in the menu bar, not Hammerspoon's own hammer.
hs.menuIcon(false)
hs.dockIcon(false)
