-- MooWidgets | 哞札特 | One private instance per host addon.
local _,ns=...
local W=ns.MooWidgets
local C=W.colors
local root,locked
function W.locked()
 if locked then return locked() end
 return InCombatLockdown and InCombatLockdown()
end

function W.root()
 -- assert returns its message too, which CreateFrame would read as a template.
 assert(root,"Call MooWidgets.attach(mainWindow) first")
 return root
end

function W.attach(window,options)
 assert(not root,"MooWidgets is already attached")
 assert(window and window:GetName(),"MooWidgets requires a named main window")
 options=options or {}
 root,locked=window,options.locked
 for k,v in pairs(options.labels or {}) do W.labels[k]=v end
 root:HookScript("OnShow",function() W.escapeTarget(root) end)
 root:HookScript("OnHide",function()
  if W.hideMenu then W.hideMenu() end
  W.dismissConfirm()
  W.escapeTarget(nil)
 end)
 if root:IsShown() then W.escapeTarget(root) end
 return W
end

function W.place(o,parent,x,y,w,h)
 o:ClearAllPoints()
 o:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
 o:SetSize(w,h)
 return o
end

function W.rect(p,x,y,w,h,color,layer,order)
 local t=p:CreateTexture(nil,layer or "BACKGROUND",nil,order or 1)
 t:SetColorTexture(unpack(color))
 return W.place(t,p,x,y,w,h)
end

function W.image(p,x,y,w,h,key)
 local t=W.place(p:CreateTexture(nil,"ARTWORK"),p,x,y,w,h)
 if key then t:SetTexture(W.media..key..".tga") end
 return t
end

-- The full preset contains the product badges. Every preset includes the two Moo marks.
function W.brand(p,x,y,size,product)
 local key=size<32 and "mini" or product or "crest"
 return W.image(p,x,y,size,size,key)
end

function W.text(p,x,y,w,h,value,size,color,align)
 local font=W.place(p:CreateFontString(nil,"OVERLAY"),p,x,y,w,h)
 font:SetFont(STANDARD_TEXT_FONT,size or 14,"")
 font:SetJustifyH(align or "LEFT")
 font:SetWordWrap(false)
 font:SetTextColor(unpack(color or C.text))
 font:SetText(value or "")
 return font
end

-- Inset the filling by one pixel so the frame background is also its outline.
local function plate(p,fill,edge)
 local outline=p:CreateTexture(nil,"BACKGROUND",nil,-8)
 outline:SetAllPoints(p)
 outline:SetColorTexture(unpack(edge or C.border))
 local inside=p:CreateTexture(nil,"BACKGROUND",nil,-7)
 inside:SetPoint("TOPLEFT",p,"TOPLEFT",1,-1)
 inside:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",-1,1)
 inside:SetColorTexture(unpack(fill))
 return inside,outline
end

function W.panel(p,titleHeight)
 plate(p,C.panel)
 if titleHeight then
  W.rect(p,1,1,p:GetWidth()-2,titleHeight-1,C.head)
  W.rect(p,1,titleHeight,p:GetWidth()-2,1,C.line)
 end
end

-- Only the top window in this addon should respond to Escape. Keep other addons' entries intact.
local escapeName
function W.escapeTarget(p)
 if escapeName then
  for i=#UISpecialFrames,1,-1 do
   if UISpecialFrames[i]==escapeName then table.remove(UISpecialFrames,i);break end
  end
 end
 escapeName=p and p:GetName()
 if escapeName then
  for _,name in ipairs(UISpecialFrames) do if name==escapeName then return end end
  UISpecialFrames[#UISpecialFrames+1]=escapeName
 end
end

local function clickable(p,x,y,w,h,fn)
 local b=W.place(CreateFrame("Button",nil,p),p,x,y,w,h)
 b:SetScript("OnClick",function(self)
  if not W.locked() then fn(self) end
 end)
 return b
end

function W.button(p,x,y,w,h,title,fn,style,icon)
 local b=clickable(p,x,y,w,h,fn)
 local primary=style=="primary" or style==true
 local idle=primary and C.primary or style=="danger" and C.warn or style=="field" and C.field or C.normal
 local hover=primary and C.primaryHover or style=="danger" and C.warnHover or C.hover
 local fill,border=plate(b,idle)
 b.label=W.text(b,3,0,w-6,h,title,h<28 and 13 or 14,nil,"CENTER")
 if icon then
  local size=math.min(18,h-10)
  b.icon=W.image(b,10,math.floor((h-size)/2),size,size,icon)
  b.icon:SetVertexColor(unpack(C.gold))
  W.place(b.label,b,12+size,0,w-size-20,h)
 end
 function b:highlight(selected)
  self.selected=selected
  fill:SetColorTexture(unpack(selected and C.active or idle))
  border:SetColorTexture(unpack((selected or primary) and C.accent or C.border))
 end
 b:highlight(false)
 b:SetScript("OnEnter",function()
  fill:SetColorTexture(unpack(hover))
  border:SetColorTexture(unpack(C.accent))
 end)
 b:SetScript("OnLeave",function(self) self:highlight(self.selected) end)
 return b
end

function W.close(p,x,y)
 local b=clickable(p,x,y,26,26,function() p:Hide() end)
 local icon=W.image(b,3,3,20,20,"x")
 icon:SetVertexColor(unpack(C.muted))
 b:SetScript("OnEnter",function() icon:SetVertexColor(unpack(C.gold)) end)
 b:SetScript("OnLeave",function() icon:SetVertexColor(unpack(C.muted)) end)
 return b
end

-- A form keeps its own bindings. Refreshing a different form never overwrites a draft.
function W.bind(form,redraw)
 form.bindings=form.bindings or {}
 form.bindings[#form.bindings+1]=redraw
end
function W.refresh(form)
 for _,redraw in ipairs(form.bindings or {}) do redraw() end
end

function W.input(parent,x,y,w,h,onChange)
 local box=W.place(CreateFrame("EditBox",nil,parent),parent,x,y,w,h)
 local _,border=plate(box,C.field)
 box:SetAutoFocus(false)
 box:SetFont(STANDARD_TEXT_FONT,14,"")
 box:SetTextInsets(8,8,0,0)
 box:SetTextColor(unpack(C.text))
 box:SetScript("OnEditFocusGained",function(self)
  self.beforeEdit=self:GetText()
  border:SetColorTexture(unpack(C.accent))
 end)
 box:SetScript("OnEditFocusLost",function() border:SetColorTexture(unpack(C.border)) end)
 box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
 box:SetScript("OnEscapePressed",function(self)
  self:SetText(self.beforeEdit or "")
  self:ClearFocus()
 end)
 box:SetScript("OnHide",function(self) self:ClearFocus() end)
 if onChange then
  box:SetScript("OnTextChanged",function(self) onChange(self:GetText()) end)
 end
 return box
end

function W.field(form,y,title,key,width)
 local row=W.place(CreateFrame("Frame",nil,form),form,20,y,form:GetWidth()-44,32)
 local x=row:GetWidth()-width
 W.text(row,0,0,x-6,32,title)
 local input=W.input(row,x,2,width,28,function(v) form.state[key]=v end)
 W.bind(form,function() input:SetText(form.state[key] or "") end)
 return input,row
end

function W.segments(form,y,title,labels,key,area)
 area=area or math.min(300,form:GetWidth()-160)
 local group={}
 local width=math.floor((area-(#labels-1)*4)/#labels)
 W.text(form,20,y,form:GetWidth()-area-50,32,title)
 local function update()
  for i,b in ipairs(group) do b:highlight(i==form.state[key]) end
 end
 for i,v in ipairs(labels) do
  local index=i
  group[i]=W.button(form,form:GetWidth()-24-area+(i-1)*(width+4),y+2,width,28,v,function()
   form.state[key]=index
   update()
   if form.changed then form.changed() end
  end)
 end
 W.bind(form,update)
 return group
end

function W.check(form,x,y,w,title,read,write)
 local b=clickable(form,x,y,w,30,function(self)
  write(not read())
  self:paint()
 end)
 b.label=W.text(b,24,0,w-24,30,title)
 local edge=W.rect(b,0,7,16,16,C.border)
 W.rect(b,1,8,14,14,C.field,"BORDER")
 local mark=W.rect(b,3,10,10,10,C.gold,"ARTWORK")
 function b:paint() mark:SetShown(read()) end
 b:SetScript("OnEnter",function() edge:SetColorTexture(unpack(C.accent)) end)
 b:SetScript("OnLeave",function() edge:SetColorTexture(unpack(C.border)) end)
 W.bind(form,function() b:paint() end)
 return b
end

function W.tabs(parent,x,y,labels,selectTab,icons,width)
 local tabs={}
 width=width or 110
 for i,name in ipairs(labels) do
  local index=i
  local b=clickable(parent,x+(width+4)*(i-1),y,width,55,function() selectTab(index) end)
  local icon=icons and icons[i]
  if icon then b.icon=W.image(b,10,19,16,16,icon) end
  b.label=W.text(b,icon and 34 or 3,0,width-(icon and 35 or 6),55,name,15,nil,icon and "LEFT" or "CENTER")
  b.underline=W.rect(b,4,52,width-8,3,C.gold)
  function b:paint(selected,hover)
   self.selected=selected
   local color=selected and C.gold or hover and C.text or C.muted
   self.label:SetTextColor(unpack(color))
   if self.icon then self.icon:SetVertexColor(unpack(color)) end
   self.underline:SetShown(selected)
  end
  b:SetScript("OnEnter",function(self) self:paint(self.selected,true) end)
  b:SetScript("OnLeave",function(self) self:paint(self.selected,false) end)
  b:paint(false)
  tabs[i]=b
 end
 return tabs
end

function W.scroller(p,x,y,w,h)
 local view=W.place(CreateFrame("ScrollFrame",nil,p),p,x,y,w-9,h)
 local body=CreateFrame("Frame",nil,view)
 body:SetSize(w-9,h)
 view:SetScrollChild(body)
 local bar=W.place(CreateFrame("Slider",nil,p),p,x+w-7,y,7,h)
 bar:SetOrientation("VERTICAL")
 W.rect(bar,2,0,3,h,C.line)
 local thumb=bar:CreateTexture(nil,"ARTWORK")
 thumb:SetColorTexture(unpack(C.border))
 thumb:SetSize(6,30)
 bar:SetThumbTexture(thumb)
 local page={content=body,offset=0,limit=0,bar=bar}
 function page:ScrollTo(value)
  self.offset=math.max(0,math.min(self.limit,value))
  view:SetVerticalScroll(self.offset)
  bar:SetValue(self.offset)
 end
 function page:SetContentHeight(size)
  body:SetHeight(math.max(h,size))
  self.limit=math.max(0,size-h)
  bar:SetMinMaxValues(0,math.max(1,self.limit))
  thumb:SetHeight(math.max(26,h*h/math.max(h,size)))
  bar:SetShown(self.limit>0)
  self:ScrollTo(self.offset)
 end
 bar:SetScript("OnValueChanged",function(_,v)
  page.offset=v
  view:SetVerticalScroll(v)
 end)
 view:EnableMouseWheel(true)
 view:SetScript("OnMouseWheel",function(_,step) page:ScrollTo(page.offset-step*55) end)
 return page
end

-- The dialog is shared, but its pending action is discarded on every dismissal.
local popup
function W.dismissConfirm()
 if popup then popup:Hide() end
end
function W.confirm(title,message,verb,accept,danger)
 if W.hideMenu then W.hideMenu() end
 if not popup then
  local f=CreateFrame("Frame",W.prefix.."Confirm",W.root())
  popup=f
  f:Hide()
  f:SetFrameStrata("DIALOG")
  f:SetAllPoints(W.root())
  f:EnableMouse(true)
  local shade=f:CreateTexture(nil,"BACKGROUND")
  shade:SetAllPoints(f)
  shade:SetColorTexture(0,0,.03,.65)
  f:SetScript("OnMouseDown",function() f:Hide() end)
  local card=CreateFrame("Frame",nil,f)
  card:SetSize(390,180)
  card:SetPoint("CENTER")
  card:EnableMouse(true)
  W.panel(card,42)
  f.heading=W.text(card,16,4,350,34,"",16,C.gold)
  f.message=W.text(card,16,48,358,76)
  f.message:SetWordWrap(true)
  W.button(card,152,134,100,32,W.labels.cancel,function() f:Hide() end)
  local function proceed()
   local action=f.pending
   f:Hide()
   if action then action() end
  end
  f.accept=W.button(card,262,134,110,32,"",proceed,"primary")
  f.danger=W.button(card,262,134,110,32,"",proceed,"danger")
  f:SetScript("OnHide",function()
   f.pending=nil
   W.escapeTarget(W.root():IsShown() and W.root() or nil)
  end)
 end
 popup.heading:SetText(title)
 popup.message:SetText(message)
 local b=danger and popup.danger or popup.accept
 b.label:SetText(verb)
 popup.danger:SetShown(danger==true)
 popup.accept:SetShown(not danger)
 popup.pending=accept
 popup:Show()
 W.escapeTarget(popup)
end
