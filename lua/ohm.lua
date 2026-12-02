-- APP: ЗАКОН ОМА
-- ВВОД меняет расчёт. ВЛЕВО/ВПРАВО — поле и разряд, ВВЕРХ/ВНИЗ — цифра.
-- Created on: Dec 2, 2026
-- Author: MIF

local fields={{"В, ОМ","ТОК","А"},{"А, ОМ","НАПРЯЖЕНИЕ","В"},{"В, А","СОПРОТИВЛЕНИЕ","ОМ"}}
local mode,sel=1,1
local digits={0,0,5,0,0,1,0,0}
local w=dev.width()
local bg=dev.rgb(13,21,32)
local cyan=dev.rgb(90,240,217)
-- Форматирование без %f/%g: работает и с облегчённой библиотекой STM32.
local function number_text(value)
  if value~=value or math.abs(value)==math.huge then return "ОШИБКА" end
  if value==0 then return "0" end
  local sign=value<0 and "-" or ""
  local magnitude,exp=math.abs(value),0
  while magnitude>=10 do magnitude=magnitude/10;exp=exp+1 end
  while magnitude<1 do magnitude=magnitude*10;exp=exp-1 end
  local scaled=math.floor(magnitude*100000+.5)
  if scaled>=1000000 then scaled=100000;exp=exp+1 end
  local digits=("%06d"):format(scaled)
  if exp>=6 or exp< -3 then
    local mantissa=(digits:sub(1,1).."."..digits:sub(2)):gsub("0+$",""):gsub("%.$","")
    return sign..mantissa.."e"..exp
  end
  local split=exp+1
  if split<=0 then digits="0."..string.rep("0",-split)..digits
  elseif split<#digits then digits=digits:sub(1,split).."."..digits:sub(split+1) end
  if digits:find(".",1,true) then digits=digits:gsub("0+$",""):gsub("%.$","") end
  return sign..digits
end

local function value(i)
  return (digits[i]*1000+digits[i+1]*100+digits[i+2]*10+digits[i+3])/10
end
local function draw()
  dev.rect(0,19,w,86,bg,true)
  local f=fields[mode]
  dev.print(5,22,f[1],cyan,bg,dev.FONT_SMALL)
  for i=1,8 do
    local x=5+(i-1)*15+(i>3 and 6 or 0)+(i>4 and 6 or 0)+(i>7 and 6 or 0)
    local c=i==sel and dev.rgb(25,112,112) or dev.rgb(30,46,65)
    dev.rect(x,40,13,22,c,true)
    dev.print(x+3,45,tostring(digits[i]),dev.WHITE,c,dev.FONT_SMALL)
  end
  dev.print(49,45,".",dev.WHITE,bg,dev.FONT_SMALL)
  dev.print(121,45,".",dev.WHITE,bg,dev.FONT_SMALL)
  local a,b=value(1),value(5)
  local v=(mode==2) and a*b or (b~=0 and a/b or nil)
  dev.print(5,75,f[2],cyan,bg,dev.FONT_SMALL)
  dev.print(5,90,v and (number_text(v).." "..f[3]) or "ДЕЛЕНИЕ НА НОЛЬ",dev.WHITE,bg,dev.FONT_SMALL)
end

dev.cls(bg)
dev.print(5,3,"ЗАКОН ОМА",dev.WHITE,bg,dev.FONT_SMALL)
if w>=280 then dev.print(5,111,"СТРЕЛКИ - ВВОД ЧИСЕЛ, ВВОД - РЕЖИМ",cyan,bg,dev.FONT_SMALL) end
draw(); dev.flush_buttons()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  if dev.btn(dev.BTN_LEFT) then sel=(sel-2)%8+1; draw()
  elseif dev.btn(dev.BTN_RIGHT) then sel=sel%8+1; draw()
  elseif dev.btn(dev.BTN_UP) then digits[sel]=(digits[sel]+1)%10; draw()
  elseif dev.btn(dev.BTN_DOWN) then digits[sel]=(digits[sel]+9)%10; draw()
  elseif dev.btn(dev.BTN_OK) then mode=mode%#fields+1; draw() end
  dev.delay(12)
end
