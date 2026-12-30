-- MooGrouper-specific menu. Only the basic search and the display live here.
local _,G=...
local L=G.L
local U,W=G.UI,G.MooWidgets
local S=W.colors
local visible=6
local function basic(query)
 local items={}
 local q=query:lower():match("^%s*(.-)%s*$")
 for _,item in ipairs(G.options) do
  if item.search:find(q,1,true) then items[#items+1]=item end
 end
 return {items=items}
end
local function thumb(parent)
 -- Tiny silhouette drawn using the theme, independent of font emoji coverage.
 local function block(x,y,w,h) W.rect(parent,x,y,w,h,S.blue,"ARTWORK") end
 block(9,13,4,11);block(15,12,12,11);block(26,12,3,6)
 block(18,9,5,4);block(20,5,4,6);block(21,4,2,2)
end
function U.dungeonPicker(host)
 local menu
 local button=W.button(host,110,50,348,29,"",function(self)
  if not menu then menu=U.dungeonMenu(host,self) end
  menu:open()
 end,"field")
 W.place(button.label,button,9,0,314,29)
 button.label:SetJustifyH("LEFT")
 W.image(button,324,6,17,17,"down"):SetVertexColor(unpack(S.muted))
 function button:refresh()
  local item=G.options[host.state.d]
  U.dungeonTitle(self.label,item and item.label or W.labels.choose,314,14)
 end
 function button:refreshLevel()
  if menu and menu:IsShown() and menu.level~=G.levelFor(host.state.leader) then menu:update() end
 end
 button.read=function() return host.state.d end
 W.bind(host,function() button:refresh() end)
 host:HookScript("OnHide",function() if menu then menu:Hide() end end)
 return button
end

function U.dungeonMenu(host,owner)
 local plus=G.feature("I1")
 local f=CreateFrame("Frame","MooGrouper_Dungeons"..(plus and "Plus" or "Basic"),host)
 f:Hide()
 f:SetAllPoints(UIParent)
 f:SetFrameStrata("FULLSCREEN_DIALOG")
 f:EnableMouse(true)
 f:SetScript("OnMouseDown",function() f:Hide() end)
 local card=CreateFrame("Frame",nil,f)
 card:SetSize(438,354)
 card:SetPoint("TOPLEFT",owner,"BOTTOMLEFT",-90,-3)
 card:SetClampedToScreen(true)
 card:EnableMouse(true)
 card:EnableMouseWheel(true)
 W.panel(card)
 local controls,rows={},{}
 local function control(key,x,w,title,gate)
  local b
  if gate and not plus then b=U.lockedFeature(card,x,7,w,30,title,gate)
  else b=W.button(card,x,7,w,30,title,function() f:update(key) end,"field") end
  controls[key]=b
  return b
 end
 control("all",8,86,L.ALL_DUNGEONS)
 control("fav",98,99,L.FAVORITES,"I3")
 control("down",207,84,L.HIGH_FIRST,"I1")
 control("up",295,84,L.LOW_FIRST,"I1")
 local like=control("recommended",383,47,"","I2")
 local icon=W.place(CreateFrame("Frame",nil,like),like,plus and 4 or 10,1,32,27)
 thumb(icon)
 if plus then
  like:HookScript("OnEnter",function(self)
   GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
   GameTooltip:SetText(L.FIT_LEVEL,unpack(S.gold))
   GameTooltip:Show()
  end)
  like:HookScript("OnLeave",function() GameTooltip:Hide() end)
 end
 local edit=W.input(card,8,44,422,29,function() f:update() end)
 edit:SetMaxLetters(48)
 local placeholder=W.text(edit,9,0,395,29,L.DUNGEON_SEARCH,13,S.muted)
 W.text(card,14,74,240,24,L.DUNGEON,13,S.muted)
 W.text(card,243,74,48,24,L.SIZE,13,S.muted,"CENTER")
 W.text(card,294,74,94,24,L.LEVEL_RANGE,13,S.muted,"CENTER")
 W.text(card,390,74,40,24,L.FAVORITE,13,S.muted,"CENTER")
 local empty=W.text(card,10,153,418,30,"",14,S.muted,"CENTER")
 local count=W.text(card,12,318,160,30,"",13,S.muted)
 W.text(card,175,318,250,30,plus and L.FAVORITE_HELP or L.PLUS_ONLY,13,plus and S.muted or S.gold,"RIGHT")
 local first,cursor,view=0,1,nil
 local function choose(key)
  if not key or G.locked() or not f:IsShown() then return end
  if plus and not G.feature("I1") then f:Hide();return end
  f:Hide()
  owner.write(key)
  owner:refresh()
 end
 for i=1,visible do
  local y=99+(i-1)*36
  local b=W.button(card,8,y,380,34,"",function(self) choose(self.key) end,"field")
  b.art=W.image(b,4,4,49,26)
  W.place(b.label,b,60,0,174,34)
  b.label:SetJustifyH("LEFT")
  b:HookScript("OnEnter",function(self)
   if not self.key then return end
   GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
   GameTooltip:SetText(G.options[self.key].label)
   GameTooltip:Show()
  end)
  b:HookScript("OnLeave",function() GameTooltip:Hide() end)
  b.size=W.text(b,235,0,48,34,"",13,S.text,"CENTER")
  b.range=W.text(b,286,0,94,34,"",13,S.gold,"CENTER")
  if plus then
   b.star=W.button(card,390,y,40,34,"☆",function() f:update("star",b.key) end,"field")
  else b.star=U.lockedFeature(card,390,y,40,34,"☆","I3") end
  rows[i]=b
 end
 local function paint()
  local n=#view.items
  first=math.max(0,math.min(first,n-visible))
  for i,b in ipairs(rows) do
   local item=view.items[first+i]
   b.key=item and item.key
   b:SetShown(item~=nil);b.star:SetShown(item~=nil)
   if item then
    local d=G.dungeons[item.key]
    U.dungeonTitle(b.label,d[1],174,14)
    b.art:SetTexture(W.media.."scene"..d[3]..".tga")
    b.size:SetText(L.SIZE_VALUE:format(G.capacity(item.key)))
    b.range:SetText(d.range)
    b:highlight(first+i==cursor)
    if plus then
     local saved=view.favorites[item.key]
     b.star.label:SetText(saved and "★" or "☆")
     b.star.label:SetTextColor(unpack(saved and S.gold or S.muted))
    end
   end
  end
  empty:SetShown(n==0)
  empty:SetText(view.unknown and L.NO_LEVEL or L.NO_DUNGEON)
  count:SetText(L.DUNGEON_COUNT:format(n))
 end
 function f:update(action,id)
  if not self:IsShown() or G.locked() then return end
  self.level=G.levelFor(host.state.leader)
  local q=edit:GetText()
  placeholder:SetShown(q=="")
  if plus then
   local ok,result=G.runPlus("picker",G,host.state.leader,q,action,id)
   if not ok or not result then self:Hide();return end
   view=result
  else view=basic(q) end
  controls.all:highlight(not view.only)
  if plus then
   controls.fav:highlight(view.only)
   for _,key in ipairs({"up","down","recommended"}) do controls[key]:highlight(view.mode==key) end
  end
  if action~="star" then
   first,cursor=0,1
   if q=="" then
    for i,v in ipairs(view.items) do if v.key==owner.read() then cursor=i;break end end
    first=math.max(0,cursor-visible)
   end
  end
  cursor=math.min(cursor,math.max(1,#view.items))
  paint()
 end
 card:SetScript("OnMouseWheel",function(_,step)
  first=math.max(0,math.min(first-step,#view.items-visible))
  cursor=math.max(first+1,math.min(cursor,first+visible))
  paint()
 end)
 edit:SetScript("OnEscapePressed",function() f:Hide() end)
 local function composing() return edit.IsInIMECompositionMode and edit:IsInIMECompositionMode() end
 edit:SetScript("OnEnterPressed",function()
  if not composing() and view.items[cursor] then choose(view.items[cursor].key) end
 end)
 if edit.HasScript and edit:HasScript("OnArrowPressed") then
  edit:SetScript("OnArrowPressed",function(_,key)
   if composing() or (key~="UP" and key~="DOWN") then return end
   cursor=math.max(1,math.min(#view.items,cursor+(key=="UP" and -1 or 1)))
   first=math.max(cursor-visible,math.min(first,cursor-1))
   paint()
  end)
 end
 function f:open()
  W.hideMenu()
  edit:SetText("")
  self:Show()
  self:update()
  if self:IsShown() then owner:highlight(true);W.escapeTarget(self);edit:SetFocus() end
 end
 f:SetScript("OnHide",function()
  edit:ClearFocus()
  owner:highlight(false)
  W.escapeTarget(host:IsShown() and host or G.window:IsShown() and G.window or nil)
 end)
 f.rows,f.controls,f.edit,f.card=rows,controls,edit,card
 return f
end
