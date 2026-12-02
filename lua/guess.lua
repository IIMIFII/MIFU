-- APP: УГАДАЙ ЧИСЛО
-- ВВЕРХ и ВНИЗ — выбрать число, ВВОД — проверить, НАЗАД — выход.
-- Created on: Dec 2, 2026
-- Author: MIF

local background = dev.rgb(14, 16, 26)
local answer, choice, attempts = 0, 10, 0
local finished = false
math.randomseed(dev.millis())

local function number()
  dev.rect(8, 39, 72, 24, background, true)
  dev.print(8, 42, tostring(choice), dev.WHITE, background, dev.FONT_MEDIUM)
end

local function message(text, color)
  dev.rect(8, 72, dev.width() - 16, 31, background, true)
  dev.print(8, 74, text, color, background, dev.FONT_SMALL)
end

local function start()
  answer, choice, attempts = math.random(1, 20), 10, 0
  finished = false
  number()
  message("НАЙДИ ЧИСЛО ОТ 1 ДО 20", dev.CYAN)
end

dev.cls(background)
dev.print(8, 6, "УГАДАЙ ЧИСЛО", dev.YELLOW, background, dev.FONT_MEDIUM)
dev.print(8, 112, "ВВЕРХ/ВНИЗ - ЧИСЛО, ВВОД - ПРОВЕРИТЬ", dev.GREY, background, dev.FONT_SMALL)
dev.flush_buttons()
start()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  if not finished then
    if dev.btn(dev.BTN_UP) then choice = choice % 20 + 1; number() end
    if dev.btn(dev.BTN_DOWN) then choice = (choice + 18) % 20 + 1; number() end
  end
  if dev.btn(dev.BTN_OK) then
    if finished then
      start()
    else
      attempts = attempts + 1
      if choice == answer then
        finished = true
        message("УГАДАЛ! ПОПЫТОК: " .. attempts .. ". ВВОД - СНОВА", dev.GREEN)
      else
        local hint = choice < answer and "ЗАГАДАННОЕ ЧИСЛО БОЛЬШЕ" or "ЗАГАДАННОЕ ЧИСЛО МЕНЬШЕ"
        message(hint, dev.YELLOW)
      end
    end
  end
  dev.delay(10)
end
