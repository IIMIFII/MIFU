-- APP: КОСМОКУРЬЕР
-- Доставьте 12 контейнеров. ВВЕРХ/ВНИЗ — манёвр, НАЗАД — выход.
-- Created on: Dec 2, 2026
-- Author: MIF

local tile, top = 14, 33
local w, h = dev.width(), dev.height()
local cols, rows = (w-12)//tile, math.min(7,(h-top-8)//tile)
local left = (w-cols*tile)//2
local bg = dev.rgb(7,12,25)
local colors = {
  ["."]=bg, s=dev.rgb(40,64,102), S=dev.rgb(116,149,201),
  b=dev.rgb(44,103,204), c=dev.rgb(80,224,255), w=dev.WHITE,
  p=dev.rgb(224,94,164), y=dev.rgb(255,209,94),
  g=dev.rgb(34,176,132), G=dev.rgb(111,255,194),
  m=dev.rgb(95,59,88), M=dev.rgb(179,113,117)
}
local art = {
 empty={},
 ship={"....c....","...ccc...","...bwb...","..bbbbb..",".cbbpbbc.","ccbbpbbcc","cbbbbbbbc","..y.y.y..","...y.y..."},
 cargo={".........","..ggggg..",".gGGGGGg.",".gGgggGg.",".gGgygGg.",".gGgggGg.",".gGGGGGg.","..ggggg..","........."},
 rock={"...MM....","..MMMMm..",".MMmMMmm.","MMMMmmmmm","MMMmmmmmm",".MmmmmmM.","..mmmMM..","...mMM...","........."}
}
local pixels = {}
for key, shape in pairs(art) do
  for variant=0,3 do
    local out={}
    for y=0,tile-1 do
      for x=0,tile-1 do
        local c=shape[y-1] and shape[y-1]:sub(x-1,x-1) or "."
        if x<2 or x>10 or c=="" then c="." end
        if c=="." and (x*7+y*13+variant*17)%47==0 then c=variant==0 and "S" or "s" end
        out[#out+1]=string.pack("<I2",colors[c])
      end
    end
    pixels[key..variant]=table.concat(out)
  end
end
local grid, drawn, player, lives, score, turns, flash, last
local ship_x=2
local function cell(x,y)
  local kind=grid[y][x]
  if x==ship_x and y==player then kind="ship" end
  if kind==drawn[y][x] then return end
  drawn[y][x]=kind
  dev.blit(left+(x-1)*tile,top+(y-1)*tile,tile,tile,pixels[kind..((x+y*3)%4)])
end

local function hud()
  dev.rect(5,18,w-10,13,bg,true)
  dev.print(6,19,("ГРУЗ %02d/12  КОРПУС %d/3"):format(score,lives),colors.G,bg,dev.FONT_SMALL)
end

local function collision()
  local item=grid[player][ship_x]
  if item=="empty" then return end
  grid[player][ship_x]="empty"
  if item=="cargo" then
    score=score+1
    dev.beep(1500,45)
  else
    lives=lives-1
    dev.beep(220,110)
    flash=dev.millis()+160
    dev.rect(left-2,top-2,cols*tile+4,rows*tile+4,colors.p,false)
  end
  hud()
end

local function begin()
  grid,drawn={},{}
  player,lives,score,turns,flash=(rows+1)//2,3,0,0,0
  dev.cls(bg)
  dev.print(6,2,"КОСМОКУРЬЕР",colors.c,bg,dev.FONT_SMALL)
  if w>=300 then dev.print(143,2,"ВВЕРХ/ВНИЗ - МАНЁВР",colors.S,bg,dev.FONT_SMALL) end
  hud()
  for y=1,rows do
    grid[y],drawn[y]={},{}
    for x=1,cols do grid[y][x]="empty"; cell(x,y) end
  end
  last=dev.millis()
end

local function move(d)
  local next_row=math.max(1,math.min(rows,player+d))
  if next_row==player then return end
  local old=player
  player=next_row
  collision()
  cell(ship_x,old)
  cell(ship_x,player)
end

math.randomseed(dev.millis())
dev.flush_buttons()
begin()
while true do
  if dev.btn(dev.BTN_BACK) then dev.exit() end
  if lives==0 or score>=12 then
    dev.rect(5,18,w-10,13,bg,true)
    dev.print(6,19,lives==0 and "АВАРИЯ. ВВОД - СНОВА" or "ГРУЗ ДОСТАВЛЕН! ВВОД - СНОВА",colors.y,bg,dev.FONT_SMALL)
    while not dev.btn(dev.BTN_OK) do
      if dev.btn(dev.BTN_BACK) then dev.exit() end
      dev.delay(12)
    end
    begin()
  end
  if dev.btn(dev.BTN_UP) then move(-1) end
  if dev.btn(dev.BTN_DOWN) then move(1) end
  local now=dev.millis()
  if lives>0 and score<12 and now-last>=math.max(145,280-score*10) then
    last=now
    turns=turns+1
    for y=1,rows do
      for x=1,cols-1 do grid[y][x]=grid[y][x+1] end
      grid[y][cols]="empty"
    end
    local row=math.random(rows)
    if turns%4==0 then grid[row][cols]="cargo"
    elseif turns%2==0 then grid[row][cols]="rock" end
    if turns%6==0 then grid[row%rows+1][cols]="rock" end
    collision()
    for y=1,rows do for x=1,cols do cell(x,y) end end
  end
  if flash>0 and now>=flash then
    dev.rect(left-2,top-2,cols*tile+4,rows*tile+4,bg,false)
    flash=0
  end
  dev.delay(8)
end
