-- APP: МАРКИРОВКИ
-- Коды пассивных компонентов. ВВОД — следующий тип кода.
-- Created on: Dec 2, 2026
-- Author: MIF

local modes={
 {"РЕЗИСТОР 3", "0123456789R", 3, "472"},
 {"РЕЗИСТОР 4", "0123456789R", 4, "1001"},
 {"РЕЗИСТОР EIA-96", "0123456789", 3, "01C"},
 {"КОНДЕНСАТОР", "0123456789", 3, "104"},
}
local e96={
 100,102,105,107,110,113,115,118,121,124,127,130,133,137,140,143,
 147,150,154,158,162,165,169,174,178,182,187,191,196,200,205,210,
 215,221,226,232,237,243,249,255,261,267,274,280,287,294,301,309,
 316,324,332,340,348,357,365,374,383,392,402,412,422,432,442,453,
 464,475,487,499,511,523,536,549,562,576,590,604,619,634,649,665,
 681,698,715,732,750,768,787,806,825,845,866,887,909,931,953,976
}
local mult={Z=.001,Y=.01,R=.01,X=.1,S=.1,A=1,B=10,H=10,C=100,D=1000,E=10000,F=100000}
local mode,pos,chars=1,1,{}
local bg=dev.rgb(13,21,32)
local ink,accent=dev.WHITE,dev.rgb(83,234,201)
local w=dev.width()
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

local function decode(code)
  if mode==3 then
    local n=e96[tonumber(code:sub(1,2)) or 0]
    return n and n*mult[code:sub(3,3)] or nil
  end
  if mode~=4 and code:find("R",1,true) then
    if select(2,code:gsub("R",""))~=1 then return nil end
    return tonumber((code:gsub("R",".")))
  end
  local a,b=tonumber(code:sub(1,-2)),tonumber(code:sub(-1))
  return a and b and a*10^((mode==4 and b==9) and -1 or b) or nil
end
local function set_mode()
  pos,chars=1,{}
  for i=1,#modes[mode][4] do chars[i]=modes[mode][4]:sub(i,i) end
end
local function row()
  dev.rect(0,19,w,89,bg,true)
  dev.print(6,23,modes[mode][1],accent,bg,dev.FONT_SMALL)
  for i,ch in ipairs(chars) do
    local x=6+(i-1)*25
    local c=i==pos and dev.rgb(34,101,103) or dev.rgb(35,47,63)
    dev.rect(x,40,22,23,c,true)
    dev.print(x+6,42,ch,ink,c,dev.FONT_MEDIUM)
  end
  local n=decode(table.concat(chars))
  local unit=mode==4 and "ПФ" or "ОМ"
  if n then
    if mode==4 then
      if n>=1e6 then n,unit=n/1e6,"МКФ" elseif n>=1e3 then n,unit=n/1e3,"НФ" end
    elseif n>=1e6 then n,unit=n/1e6,"МОМ"
    elseif n>=1e3 then n,unit=n/1e3,"КОМ" end
  end
  dev.print(6,74,n and (number_text(n).." "..unit) or "НЕВЕРНЫЙ КОД",ink,bg,dev.FONT_SMALL)
end
local function edit(d)
  local alphabet=modes[mode][2]
  if mode==3 and pos==3 then alphabet="ZYRXSABHCDEF" end
  local i=alphabet:find(chars[pos],1,true) or 1
  i=(i-1+d)%#alphabet+1
  chars[pos]=alphabet:sub(i,i)
end
dev.cls(bg)
dev.print(5,3,"МАРКИРОВКИ",ink,bg,dev.FONT_SMALL)
dev.print(5,112,w>=260 and "СТРЕЛКИ - КОД, ВВОД - ТИП" or "ВВОД - ТИП",accent,bg,dev.FONT_SMALL)
set_mode(); row(); dev.flush_buttons()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  if dev.btn(dev.BTN_LEFT) then pos=(pos-2)%#chars+1; row()
  elseif dev.btn(dev.BTN_RIGHT) then pos=pos%#chars+1; row()
  elseif dev.btn(dev.BTN_UP) then edit(1); row()
  elseif dev.btn(dev.BTN_DOWN) then edit(-1); row()
  elseif dev.btn(dev.BTN_OK) then mode=mode%#modes+1; set_mode(); row() end
  dev.delay(12)
end
