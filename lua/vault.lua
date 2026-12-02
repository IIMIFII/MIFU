-- APP: СТАНЦИЯ НОЛЬ
-- От первого лица: найдите три батареи и вернитесь к выходу.
-- Created on: Dec 2, 2026
-- Author: MIF

local map={
 "# # # # # # # # #",
 "# . . # B . . E #",
 "# . # # . # . # #",
 "# . . . . # B . #",
 "# # . # . # # . #",
 "# B . # . . . . #",
 "# # # # # # # # #"
}
for y,s in ipairs(map) do map[y]={}; for c in s:gmatch("%S") do table.insert(map[y],c) end end
local w,h=dev.width(),dev.height()
local footer=22
local view_h=math.min(122,h-footer)
local sky,floor=dev.rgb(13,20,42),dev.rgb(33,22,44)
local ink,accent=dev.rgb(6,10,20),dev.rgb(117,239,255)
local x,y,angle=2.5,2.5,0
local count=0
local columns=math.min(96,w//3)
local step=w//columns
local pi=math.pi
local old={}
local shade={}
for i=0,15 do shade[i]=dev.rgb(23+i*7,31+i*8,53+i*10) end

local function at(xp,yp)
  local row=map[math.floor(yp)]
  return row and row[math.floor(xp)] or "#"
end

local function cast(a)
  local dx,dy=math.cos(a),math.sin(a)
  local g={}
  for i=1,130 do
    local d=i*.065
    local tile=at(x+dx*d,y+dy*d)
    if tile=="#" then return d,g end
    if tile=="B" or tile=="E" then
      local cx,cy=math.floor(x+dx*d)+.5,math.floor(y+dy*d)+.5
      local ax,ay=x+dx*d-cx,y+dy*d-cy
      if not g.d and ax*ax+ay*ay<.055 then g={d=d,tile=tile} end
    end
  end
  return 8,g
end

local function render()
  for i=0,columns-1 do
    local offset=((i+.5)/columns-.5)*1.12
    local d,light=cast(angle+offset)
    local half=math.min(view_h//2,math.floor(view_h*.43/(d*math.cos(offset))))
    local level=math.max(0,math.min(15,math.floor(16-d*4)))
    local adj=d
    local lt=light.d and math.max(1,math.min(view_h//3,math.floor(view_h*.13/light.d))) or 0
    local color=light.tile=="B" and dev.rgb(96,255,158) or dev.rgb(255,144,82)
    local prior=old[i]
    if not prior or prior[1]~=half or prior[2]~=level or prior[3]~=lt or prior[4]~=color then
      local sx=i*step
      local mid=view_h//2
      if mid>half then dev.rect(sx,0,step,mid-half,sky,true) end
      dev.rect(sx,mid-half,step,2*half,shade[level],true)
      if mid+half<view_h then dev.rect(sx,mid+half,step,view_h-mid-half,floor,true) end
      if lt>0 and light.d<adj then dev.rect(sx,mid+half//3-lt,step,lt*2,color,true) end
      old[i]={half,level,lt,color}
    end
  end
end

local function status(text)
  dev.rect(0,view_h,w,footer,ink,true)
  dev.print(5,view_h+2,text or ("БАТАРЕИ %d/3"):format(count),accent,ink,dev.FONT_SMALL)
  if not text and w>=300 then dev.print(113,view_h+2,"СТРЕЛКИ: ШАГ И ПОВОРОТ",dev.WHITE,ink,dev.FONT_SMALL) end
end

dev.cls(ink); status(); render()
dev.flush_buttons()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  local dirty=false
  if dev.btn(dev.BTN_LEFT) then angle=(angle-pi/4)%(2*pi); dirty=true end
  if dev.btn(dev.BTN_RIGHT) then angle=(angle+pi/4)%(2*pi); dirty=true end
  local direction=dev.btn(dev.BTN_UP) and 1 or (dev.btn(dev.BTN_DOWN) and -1 or 0)
  if direction~=0 then
    local dx,dy=.48*direction*math.cos(angle),.48*direction*math.sin(angle)
    if at(x+dx,y)~="#" then x=x+dx; dirty=true end
    if at(x,y+dy)~="#" then y=y+dy; dirty=true end
    local tile=at(x,y)
    if tile=="B" then
      map[math.floor(y)][math.floor(x)]="."
      count=count+1; status(); dev.beep(1150,80)
    elseif tile=="E" then
      if count==3 then
        dev.beep(1540,170)
        status("СТАНЦИЯ СПАСЕНА")
        while not dev.btn(dev.BTN_BACK) do dev.delay(12) end
        dev.exit()
      else status("НУЖНЫ 3 БАТАРЕИ") end
    else status() end
  end
  if dirty then render() end
  dev.delay(10)
end
