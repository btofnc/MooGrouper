-- One transient menu for the whole addon. Choices and search text stay local to the open picker.
local _,ns=...
local W=ns.MooWidgets
local C=W.colors
local menu
local maxRows,rowH=8,26

local function itemsFor(button)
 local source=button.source
 return type(source)=="function" and source() or source
end

local function paint()
 local count=#menu.results
 local start=math.max(0,math.min(menu.first,count-maxRows))
 menu.first=start
 local top=menu.searchable and 38 or 5
 local width=menu.owner:GetWidth()
 menu.card:SetSize(width,top+rowH*math.min(maxRows,math.max(1,count))+5)
 menu.edit:SetWidth(width-12)
 menu.none:SetWidth(width-24)
 menu.none:SetPoint("TOPLEFT",menu.card,"TOPLEFT",12,-top)
 menu.none:SetShown(count==0)
 for i,b in ipairs(menu.rows) do
  local index=start+i
  local item=menu.results[index]
  b:SetShown(item~=nil)
  if item then
   W.place(b,menu.card,5,top+(i-1)*rowH,width-10,rowH)
   b.index=index
   b.label:SetWidth(width-24)
   b.label:SetText(item.label)
   b:highlight(index==menu.cursor)
  end
 end
end

local function filter(query)
 if not menu.owner then return end
 local q=query:lower():match("^%s*(.-)%s*$")
 menu.results={}
 menu.first=0
 menu.cursor=1
 for _,item in ipairs(menu.items) do
  if q=="" or item.label:lower():find(q,1,true) then
   menu.results[#menu.results+1]=item
   if q=="" and item.key==menu.owner.read() then menu.cursor=#menu.results end
  end
 end
 menu.first=math.max(0,menu.cursor-maxRows)
 paint()
end

local function choose(index)
 local item=menu.results[index]
 local owner=menu.owner
 if not item or not owner or W.locked() then return end
 menu:Hide()
 owner.write(item.key)
 owner:refresh()
end

local function move(delta)
 local n=#menu.results
 if n==0 then return end
 menu.cursor=math.min(n,math.max(1,menu.cursor+delta))
 menu.first=math.max(menu.cursor-maxRows,math.min(menu.first,menu.cursor-1))
 paint()
end

local function composing(edit)
 return edit.IsInIMECompositionMode and edit:IsInIMECompositionMode()
end

local function buildMenu()
 local f=CreateFrame("Frame",W.prefix.."Choices",W.root())
 menu=f
 f:Hide()
 f:SetAllPoints(UIParent)
 f:SetFrameStrata("FULLSCREEN_DIALOG")
 f:EnableMouse(true)
 f:SetScript("OnMouseDown",function() f:Hide() end)
 local card=CreateFrame("Frame",nil,f)
 f.card=card
 card:SetSize(300,250)
 card:EnableMouse(true)
 card:EnableMouseWheel(true)
 card:SetClampedToScreen(true)
 W.panel(card)
 local edit=W.input(card,6,5,288,28,filter)
 f.edit=edit
 edit:SetMaxLetters(48)
 edit:SetScript("OnEnterPressed",function(self)
  if not composing(self) then choose(f.cursor) end
 end)
 edit:SetScript("OnEscapePressed",function() f:Hide() end)
 if edit.HasScript and edit:HasScript("OnArrowPressed") then
  edit:SetScript("OnArrowPressed",function(self,key)
   if composing(self) then return end
   if key=="UP" then move(-1) elseif key=="DOWN" then move(1) end
  end)
 end
 f.none=W.text(card,12,38,276,rowH,W.labels.empty,13,C.muted)
 f.rows={}
 for i=1,maxRows do
  local b=W.button(card,5,0,290,rowH,"",function(self) choose(self.index) end,"field")
  W.place(b.label,b,7,0,276,rowH)
  b.label:SetJustifyH("LEFT")
  f.rows[i]=b
 end
 card:SetScript("OnMouseWheel",function(_,step)
  f.first=math.min(math.max(0,#f.results-maxRows),math.max(0,f.first-step))
  f.cursor=math.min(f.first+maxRows,math.max(f.first+1,f.cursor))
  paint()
 end)
 f:SetScript("OnHide",function()
  local owner=f.owner
  f.owner=nil
  edit:ClearFocus()
  if owner then
   owner:highlight(false)
   local host=owner.host
   W.escapeTarget(host:IsShown() and host:GetName() and host or W.root():IsShown() and W.root() or nil)
  end
 end)
end

function W.hideMenu()
 if menu then menu:Hide() end
end

local function open(owner)
 if not menu then buildMenu() end
 menu:Hide()
 menu.owner=owner
 menu.searchable=owner.searchable
 menu.items=itemsFor(owner)
 menu.card:ClearAllPoints()
 menu.card:SetPoint("TOPLEFT",owner,"BOTTOMLEFT",0,-3)
 menu.edit:SetShown(menu.searchable)
 menu.edit:SetText("")
 filter("")
 menu:Show()
 owner:highlight(true)
 W.escapeTarget(menu)
 if menu.searchable then menu.edit:SetFocus() end
end

function W.picker(parent,x,y,w,source,read,write,searchable,host)
 assert(w>=80,"MooWidgets picker width must be at least 80")
 local button=W.button(parent,x,y,w,29,"",open,"field")
 button.source,button.read,button.write=source,read,write
 button.searchable=searchable==true
 button.host=host or parent
 W.place(button.label,button,9,0,w-34,29)
 button.label:SetJustifyH("LEFT")
 W.image(button,w-24,6,17,17,"down"):SetVertexColor(unpack(C.muted))
 function button:refresh()
  local key=self.read()
  for _,item in ipairs(itemsFor(self)) do
   if key==item.key then self.label:SetText(item.label);return end
  end
  self.label:SetText(self.searchable and W.labels.choose or "—")
 end
 button:HookScript("OnHide",function(self)
  if menu and menu.owner==self then menu:Hide() end
 end)
 W.bind(parent,function() button:refresh() end)
 return button
end
