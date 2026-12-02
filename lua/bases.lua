-- APP: BIN DEC HEX
-- Введите четыре HEX-цифры. ВВОД сбрасывает, НАЗАД закрывает.
-- Created on: Dec 2, 2026
-- Author: MIF

local value={0,0,0,0}
local pos=1
local w=dev.width()
local bg=dev.rgb(13,21,32)
local cyan=dev.rgb(95,244,221)
local function cell(i)
  local x=6+(i-1)*28
  local c=i==pos and dev.rgb(21,115,123) or dev.rgb(31,53,75)
  dev.rect(x,25,24,24,c,true)
  dev.print(x+7,27,("%X"):format(value[i]),dev.WHITE,c,dev.FONT_MEDIUM)
end
local function convert()
  dev.rect(3,56,w-6,45,bg,true)
  local n=value[1]*4096+value[2]*256+value[3]*16+value[4]
  dev.print(6,59,("DEC %u"):format(n),cyan,bg,dev.FONT_SMALL)
  local bits=""
  for i=15,0,-1 do bits=bits..((n>>i)&1) end
  dev.print(6,76,"BIN",cyan,bg,dev.FONT_SMALL)
  dev.print(6,91,bits,dev.WHITE,bg,dev.FONT_SMALL)
end

dev.cls(bg)
dev.print(6,3,"HEX / DEC / BIN",dev.WHITE,bg,dev.FONT_SMALL)
for i=1,4 do cell(i) end
convert()
dev.flush_buttons()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  local old=pos
  if dev.btn(dev.BTN_LEFT) then pos=(pos-2)%4+1
  elseif dev.btn(dev.BTN_RIGHT) then pos=pos%4+1
  elseif dev.btn(dev.BTN_UP) then value[pos]=(value[pos]+1)%16; cell(pos); convert()
  elseif dev.btn(dev.BTN_DOWN) then value[pos]=(value[pos]+15)%16; cell(pos); convert()
  elseif dev.btn(dev.BTN_OK) then value={0,0,0,0}; for i=1,4 do cell(i) end; convert() end
  if old~=pos then cell(old); cell(pos) end
  dev.delay(12)
end
