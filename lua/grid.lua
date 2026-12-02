-- APP: ЭНЕРГОУЗЕЛ
-- Изометрическая головоломка. Подтолкните батареи на отмеченные площадки.
-- Created on: Dec 2, 2026
-- Author: MIF

local levels={
 {"#######","#.....#","#.B.O.#","#..P..#","#.....#","#######"},
 {"#######","#..O..#","#..B..#","#.P.BO#","#.....#","#######"},
 {"#######","#...O.#","#.B...#","#..B.O#","#P....#","#######"}
}
local dev=dev
local w,h=dev.width(),dev.height()
local mx,my=7,6
local scale=math.min(15,(w-8)//(mx+my))
local rise=scale//2
local cx,cy=w//2,26
local bw,bh=(mx+my)*scale,(mx+my)*rise+10
local ui_bg=dev.rgb(9,16,24)
local tile1,tile2=dev.rgb(25,63,79),dev.rgb(20,51,67)
local edge=dev.rgb(48,102,118)
local teal,orange=dev.rgb(68,247,202),dev.rgb(255,177,70)
local stage,board,px,py,moves=1,nil,nil,nil,0

local function diamond(x,y,c)
  dev.triangle(x-scale,y,x,y-rise,x+scale,y,c,true)
  dev.triangle(x-scale,y,x,y+rise,x+scale,y,c,true)
  dev.line(x-scale,y,x,y+rise,edge)
  dev.line(x,y+rise,x+scale,y,edge)
end

local function block(x,y,front,side,top)
  local up=y-rise
  dev.triangle(x-scale,up,x,y,x,up+rise,front,true)
  dev.triangle(x-scale,y,x,y,x-scale,up,front,true)
  dev.triangle(x+scale,up,x,y,x,up+rise,side,true)
  dev.triangle(x+scale,y,x,y,x+scale,up,side,true)
  diamond(x,up,top)
end

local function render()
  local ox=cx-(mx-my)*scale//2
  local x0=math.max(0,ox-my*scale)
  local x1=math.min(w,ox+mx*scale)
  dev.rect(x0,cy-rise*2,x1-x0,math.min(bh+rise*2,h-cy+rise*2),ui_bg,true)
  for y=1,my do
    for x=1,mx do
      local t=board[y][x]
      local dx,dy=ox+(x-y)*scale,cy+(x+y-2)*rise
      if t.wall then
        block(dx,dy,dev.rgb(36,59,86),dev.rgb(22,42,66),dev.rgb(82,114,151))
      else
        diamond(dx,dy,(x+y)%2==0 and tile1 or tile2)
        if t.goal then dev.circle(dx,dy,math.max(2,rise//2),teal,false) end
        if t.box then
          block(dx,dy,dev.rgb(143,62,35),dev.rgb(116,47,37),t.goal and teal or orange)
        elseif px==x and py==y then
          dev.circle(dx,dy-3,math.max(3,rise-1),teal,true)
          dev.circle(dx,dy-4,2,dev.WHITE,true)
        end
      end
    end
  end
end

local function status(text)
  dev.rect(0,h-18,w,18,ui_bg,true)
  dev.print(5,h-16,text or ("%d/3  ХОДЫ %d"):format(stage,moves),teal,ui_bg,dev.FONT_SMALL)
end

local function start()
  moves=0; board={}
  for y,line in ipairs(levels[stage]) do
    board[y]={}
    for x=1,#line do
      local c=line:sub(x,x)
      board[y][x]={wall=c=="#",box=c=="B",goal=c=="O"}
      if c=="P" then px,py=x,y end
    end
  end
  render(); status()
end

local function move(dx,dy)
  local x,y=px+dx,py+dy
  local t=board[y][x]
  if t.wall then return false end
  if t.box then
    local dest=board[y+dy][x+dx]
    if dest.wall or dest.box then return false end
    t.box,dest.box=false,true
    dev.beep(650,55)
  end
  px,py,moves=x,y,moves+1
  render(); status()
  for _,row in ipairs(board) do
    for _,tile in ipairs(row) do if tile.goal and not tile.box then return false end end
  end
  return true
end

dev.cls(ui_bg)
dev.print(5,3,"ЭНЕРГОУЗЕЛ",teal,ui_bg,dev.FONT_SMALL)
if w>=300 then dev.print(112,3,"СТРЕЛКИ - ШАГ, ВВОД - СБРОС",dev.WHITE,ui_bg,dev.FONT_SMALL) end
dev.flush_buttons()
start()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  local won=false
  if dev.btn(dev.BTN_UP) then won=move(0,-1)
  elseif dev.btn(dev.BTN_DOWN) then won=move(0,1)
  elseif dev.btn(dev.BTN_LEFT) then won=move(-1,0)
  elseif dev.btn(dev.BTN_RIGHT) then won=move(1,0)
  elseif dev.btn(dev.BTN_OK) then start() end
  if won then
    status(stage==#levels and "УЗЕЛ ВКЛЮЧЁН!" or "ГОТОВО. ВВОД - ДАЛЬШЕ")
    dev.beep(1450,130)
    while not dev.btn(dev.BTN_OK) do if dev.btn(dev.BTN_BACK) then dev.exit() end; dev.delay(10) end
    stage=stage%#levels+1
    start()
  end
  dev.delay(10)
end
