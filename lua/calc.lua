-- APP: КАЛЬКУЛЯТОР
-- Четыре действия, десятичные числа и смена знака.
-- Created on: Dec 2, 2026
-- Author: MIF

local keys={"7","8","9","/","C","4","5","6","*","+/-","1","2","3","-","DEL","0",".","=","+","%"}
local w,h=dev.width(),dev.height()
local cw,ch=(w-8)//5,math.min(22,(h-42)//4)
local bg,base,focus=dev.rgb(13,20,33),dev.rgb(31,49,71),dev.rgb(15,117,129)
local text,active="0",1
local stored,op,replace=nil,nil,false
local function cell(i)
  local x=4+((i-1)%5)*cw
  local y=38+((i-1)//5)*ch
  local c=i==active and focus or base
  dev.rect(x,y,cw-2,ch-2,c,true)
  dev.print(x+((cw-2)-#keys[i]*7)//2,y+(ch-10)//2,keys[i],dev.WHITE,c,dev.FONT_SMALL)
end
local function display()
  dev.rect(4,15,w-8,20,bg,true)
  local label=(op and op.."  " or "")..text
  dev.print(5,18,label:sub(1,(w-10)//7),dev.CYAN,bg,dev.FONT_SMALL)
end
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

local function result(value) text=number_text(value) end
local function apply(a,b,operator)
  a,b=a+0.0,b+0.0
  if operator=="+" then return a+b end
  if operator=="-" then return a-b end
  if operator=="*" then return a*b end
  return a/b
end
local function tap(k)
  if k=="C" then text,stored,op,replace="0",nil,nil,false
  elseif k=="+" or k=="-" or k=="*" or k=="/" or k=="=" then
    local v=tonumber(text)
    if not v then return end
    if stored and op and not replace then result(apply(stored,v,op)) end
    stored=tonumber(text)
    op=(stored and k~="=") and k or nil
    replace=true
  elseif k=="%" or k=="+/-" then
    local v=tonumber(text)
    if v then result(k=="%" and v/100 or -v) end
  elseif k=="DEL" then
    if not replace and tonumber(text) then
      text=text:sub(1,-2); if not tonumber(text) then text="0" end
    end
  else
    if replace or text=="ОШИБКА" then text,replace="0",false end
    if #text<12 then
      if k=="." then if not text:find(".",1,true) and not text:find("e",1,true) then text=text.."." end
      elseif text=="0" then text=k
      elseif not text:find("e",1,true) then text=text..k end
    end
  end
  display()
end
dev.cls(bg)
dev.print(5,2,"КАЛЬКУЛЯТОР",dev.WHITE,bg,dev.FONT_SMALL)
display()
for i=1,#keys do cell(i) end
dev.flush_buttons()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  local prev=active
  if dev.btn(dev.BTN_LEFT) then active=(active-2)%20+1 end
  if dev.btn(dev.BTN_RIGHT) then active=active%20+1 end
  if dev.btn(dev.BTN_UP) then active=(active-6)%20+1 end
  if dev.btn(dev.BTN_DOWN) then active=(active+4)%20+1 end
  if active~=prev then cell(prev); cell(active) end
  if dev.btn(dev.BTN_OK) then tap(keys[active]) end
  dev.delay(12)
end
