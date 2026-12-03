-- APP: СТАНЦИЯ НОЛЬ
-- От первого лица: найдите три батареи и вернитесь к выходу.
-- Created on: Dec 2, 2026
-- Author: MIF
-- Изменено: Dec 3, 2026, MIF — постоянный кэш полос без выделений на кадр.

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
local step=w>=300 and 8 or 5
local columns=(w+step-1)//step
local pi=math.pi
local old={}
local cuts={0,0,0,0,0,0,0,0,0,0}
for i=1,columns*6 do old[i]=-1 end
local shade={}
for i=0,15 do shade[i]=dev.rgb(23+i*7,31+i*8,53+i*10) end

local function at(xp,yp)
  local row=map[math.floor(yp)]
  return row and row[math.floor(xp)] or "#"
end

local function cast(a)
  local dx,dy=math.cos(a),math.sin(a)
  local mx,my=math.floor(x),math.floor(y)
  local sx,sy=dx<0 and -1 or 1,dy<0 and -1 or 1
  local dtX,dtY=1/math.max(math.abs(dx),.00001),1/math.max(math.abs(dy),.00001)
  local nextX=(sx<0 and x-mx or mx+1-x)*dtX
  local nextY=(sy<0 and y-my or my+1-y)*dtY
  local d,light,kind=0,nil,nil
  for _=1,20 do
    local cell=map[my] and map[my][mx] or "#"
    if cell=="#" then return math.max(.08,d),light,kind end
    if not light and (cell=="B" or cell=="E") then
      local ax,ay=mx+.5-x,my+.5-y
      local toward=ax*dx+ay*dy
      if toward>0 and math.abs(ax*dy-ay*dx)<.24 then light,kind=toward,cell end
    end
    if nextX<nextY then d=nextX;nextX=nextX+dtX;mx=mx+sx
    else d=nextY;nextY=nextY+dtY;my=my+sy end
  end
  return 8,light,kind
end

local battery_color,exit_color=dev.rgb(96,255,158),dev.rgb(255,144,82)
local function band_color(y,t,b,lt,lb,wall,glow)
  if y>=lt and y<lb then return glow end
  if y<t then return sky end
  if y>=b then return floor end
  return wall
end
local function render()
  local mid=view_h//2
  for i=0,columns-1 do
    local offset=((i+.5)/columns-.5)*1.12
    local d,light,kind=cast(angle+offset)
    local half=math.max(1,math.min(mid,math.floor(view_h*.43/(d*math.cos(offset)))))
    local level=math.max(0,math.min(15,math.floor(16-d*4)))
    local t,b=mid-half,mid+half
    local lt,lb,glow=0,0,0
    if light and light<d then
      local size=math.max(1,math.min(view_h//4,math.floor(view_h*.13/light)))
      lt,lb=mid+half//3-size,mid+half//3+size
      glow=kind=="B" and battery_color or exit_color
    end
    local p=i*6
    local pt,pb,plt,plb,pwall,pglow=old[p+1],old[p+2],old[p+3],old[p+4],old[p+5],old[p+6]
    local wall=shade[level]
    if pt~=t or pb~=b or plt~=lt or plb~=lb or pwall~=wall or pglow~=glow then
      local sx=i*step
      local width=math.min(step,w-sx)
      cuts[1],cuts[2],cuts[3],cuts[4],cuts[5],cuts[6]=0,t,b,lt,lb,view_h
      cuts[7],cuts[8],cuts[9],cuts[10]=math.max(0,pt),math.max(0,pb),math.max(0,plt),math.max(0,plb)
      table.sort(cuts)
      for k=1,9 do
        local y0,y1=cuts[k],cuts[k+1]
        if y1>y0 then
          local color=band_color(y0,t,b,lt,lb,wall,glow)
          if pt<0 or color~=band_color(y0,pt,pb,plt,plb,pwall,pglow) then
            dev.rect(sx,y0,width,y1-y0,color,true)
          end
        end
      end
      old[p+1],old[p+2],old[p+3],old[p+4],old[p+5],old[p+6]=t,b,lt,lb,wall,glow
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
  local turn=dev.btn(dev.BTN_LEFT) and -1 or (dev.btn(dev.BTN_RIGHT) and 1 or 0)
  if turn~=0 then
    for _=1,3 do
      angle=(angle+turn*pi/12)%(2*pi)
      render()
      dev.delay(10)
    end
  end
  local dirty=false
  local direction=dev.btn(dev.BTN_UP) and 1 or (dev.btn(dev.BTN_DOWN) and -1 or 0)
  if direction~=0 then
    local dx,dy=.16*direction*math.cos(angle),.16*direction*math.sin(angle)
    for _=1,3 do
      dirty=false
      if math.abs(dx)>.00001 and at(x+dx,y)~="#" then x=x+dx; dirty=true end
      if math.abs(dy)>.00001 and at(x,y+dy)~="#" then y=y+dy; dirty=true end
      if dirty then render(); dev.delay(10) end
    end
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
    end
    if tile=="B" then render() end
  end
  dev.delay(10)
end
