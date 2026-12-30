local _,G=...
local L=G.L
local W=G.MooWidgets
local S,media=W.colors,W.media
local gold,muted,blue,green=S.gold,S.muted,S.blue,S.green
local roleColor={blue,green,S.danger}
local U={tab=1,when=1,role=1,q="",rows={},headers={},review={},members={}}
G.UI=U
local place,rect,text,image,button=W.place,W.rect,W.text,W.image,W.button

-- Re-measure only when a pooled row changes dungeon or width.
function U.dungeonTitle(label,value,width,size)
 if label.mgValue==value and label.mgWidth==width then return end
 label.mgValue,label.mgWidth=value,width
 label:SetFont(STANDARD_TEXT_FONT,size,"")
 label:SetText(value)
 if label.GetUnboundedStringWidthForText then
  local pixels=label:GetUnboundedStringWidthForText(value)
  if issecretvalue and issecretvalue(pixels) then return end
  if type(pixels)=="number" and pixels>width then
   label:SetFont(STANDARD_TEXT_FONT,math.max(12,math.floor(size*width/pixels)),"")
  end
 end
end

-- Keep a direction relative to the map, independent of resolution and UI scale.
function G.setupMinimap()
 if G.minimapButton or not Minimap or G.locked() then return end
 local map,db=Minimap,G.db
 local b=CreateFrame("Button","MooGrouperMinimapButton",map)
 G.minimapButton=b
 b:SetSize(32,32)
 b:SetFrameStrata("MEDIUM")
 b:SetFrameLevel(map:GetFrameLevel()+8)
 b:RegisterForClicks("LeftButtonUp")
 b:RegisterForDrag("LeftButton")
 b.icon=W.brand(b,0,0,32,"grouper")

 local function position()
  local x,y=-1,0
  local d=db.minimap
  if type(d)=="table" and type(d.x)=="number" and type(d.y)=="number" then
   local length=math.sqrt(d.x*d.x+d.y*d.y)
   if length>0 and length<math.huge then x,y=d.x/length,d.y/length end
  end
  if GetMinimapShape and GetMinimapShape()=="SQUARE" then
   local edge=math.max(math.abs(x),math.abs(y))
   x,y=x/edge,y/edge
  end
  b:ClearAllPoints()
  b:SetPoint("CENTER",map,"CENTER",x*(map:GetWidth()/2+9),y*(map:GetHeight()/2+9))
 end
 local function drag()
  if G.locked() then b:SetScript("OnUpdate",nil);return end
  local scale=map:GetEffectiveScale()
  local cx,cy=map:GetCenter()
  if not cx or not cy or not scale or scale<=0 then return end
  local px,py=GetCursorPosition()
  local x,y=px/scale-cx,py/scale-cy
  local length=math.sqrt(x*x+y*y)
  if length<1 then return end
  if type(db.minimap)~="table" then db.minimap={} end
  db.minimap.x,db.minimap.y=x/length,y/length
  position()
 end
 b:SetScript("OnMouseDown",function() b.dragged=false end)
 b:SetScript("OnDragStart",function()
  b.dragged=true
  if G.locked() then return end
  GameTooltip:Hide()
  b:SetScript("OnUpdate",drag)
  drag()
 end)
 local function stop() b:SetScript("OnUpdate",nil) end
 b:SetScript("OnDragStop",stop)
 b:SetScript("OnHide",stop)
 b:SetScript("OnClick",function(_,key)
  if key=="LeftButton" and not b.dragged then G.command("") end
 end)
 b:SetScript("OnEnter",function()
  if b:GetScript("OnUpdate") then return end
  GameTooltip:SetOwner(b,"ANCHOR_LEFT")
  GameTooltip:SetText("MooGrouper",unpack(gold))
  GameTooltip:AddLine(G.localVersions(),unpack(blue))
  if G.testBuild then GameTooltip:AddLine(L.SILENT,unpack(muted)) end
  GameTooltip:AddLine(L.MINIMAP_TOGGLE,1,1,1)
  GameTooltip:AddLine(L.MINIMAP_DRAG,unpack(muted))
  GameTooltip:Show()
 end)
 b:SetScript("OnLeave",function() GameTooltip:Hide() end)
 map:HookScript("OnSizeChanged",position)
 position()
end

local function roleIcon(tex,r,filled)
 tex:SetTexture(media..(filled and "role" or "empty")..r..".tga")
 tex:SetVertexColor(unpack(filled and roleColor[r] or {.41,.51,.63}))
end
-- For two-line Chinese notes prefer a natural pause. Keep the original
-- text for the tooltip and let the client wrap when it cannot be measured.
local function noteText(body,value,width)
 local measure=body.GetUnboundedStringWidthForText
 if not measure then return value end
 local function fits(s)
  local n=measure(body,s)
  if issecretvalue and issecretvalue(n) then return nil end
  if type(n)=="number" then return n<=width end
 end
 if fits(value)~=false then return value end
 local best,score=value,#value
 for _,mark in ipairs({"，","。","！","？","、"," "}) do
  local pos=1
  while true do
   local _,last=value:find(mark,pos,true)
   if not last or last==#value then break end
   local gap=math.abs(#value-last*2)
   local a,b=value:sub(1,last),value:sub(last+1)
   if gap<score and fits(a) and fits(b) then best,score=a.."\n"..b,gap end
   pos=last+1
  end
 end
 return best
end
function U.noteBlock(parent,x,y,width,title,icon)
 local box=place(CreateFrame("Frame",nil,parent),parent,x,y,width,76)
 rect(box,0,0,width,76,S.normal)
 rect(box,0,0,4,76,gold,"ARTWORK")
 image(box,14,8,15,15,icon or "flag"):SetVertexColor(unpack(gold))
 box.title=text(box,34,4,width-46,23,title or L.NOTE,14,gold)
 box.body=text(box,14,27,width-26,43,"",16,{1,.97,.88})
 box.body:SetWordWrap(true)
 box.body:SetNonSpaceWrap(true)
 box:EnableMouse(true)
 box:SetScript("OnEnter",function(self)
  GameTooltip:SetOwner(self,"ANCHOR_LEFT")
  GameTooltip:SetText(self.title:GetText(),unpack(gold))
  GameTooltip:AddLine(self.rawNote,1,1,1,true)
  GameTooltip:Show()
 end)
 box:SetScript("OnLeave",function() GameTooltip:Hide() end)
 function box:display(value)
  if self.rawNote==value then return self:IsShown() end
  self.rawNote=value
  local filled=value:find("%S")~=nil
  self.body:SetText(filled and noteText(self.body,value,width-26) or "")
  self:SetShown(filled)
  return filled
 end
 return box
end
local function set(label,t,c)
 label:SetText(t)
 label:SetTextColor(unpack(c or S.text))
end
local function versionTooltip(self)
 local peers,different,newer=G.memberVersions()
 GameTooltip:SetOwner(self,"ANCHOR_LEFT")
 GameTooltip:SetText(G.localVersions(),unpack(gold))
 if G.testBuild then GameTooltip:AddLine(L.SILENT,unpack(muted)) end
 if #peers>0 then
  GameTooltip:AddLine((L.VERSION_STATS):format(#peers-different,different-newer,newer),unpack(S.text))
 else
  GameTooltip:AddLine(L.NO_VERSIONS,unpack(muted))
 end
 GameTooltip:AddLine(G.feature("H8") and L.SHOW_REPORTS or L.SHOW_SUMMARY,unpack(blue))
 GameTooltip:Show()
end
local function drawVersions()
 U.versions:SetShown(not G.demo)
 local newer=G.newerVersion()
 U.update:SetShown(newer~=nil)
 if newer then U.update.label:SetText("v"..newer) end
 if G.demo then return end
 local peers,different=G.memberVersions()
 U.refreshVersions(peers,different)
 if different>0 then
  set(U.versionSummary,(L.VERSION_DIFF):format(different,#peers),gold)
 elseif #peers>0 then
  set(U.versionSummary,(L.VERSION_SAME):format(#peers),green)
 else
  set(U.versionSummary,L.VERSION_WAIT,muted)
 end
end
function U.result(err)
 if err then G.say(err) else G.refresh() end
end
-- A recycled row can change groups between mouse-down and mouse-up.
function U.repostButton(parent,x,y,width,finish)
 local ok,b=G.runPlus("repostButton",G,set,parent,x,y,width,finish)
 if ok then return b end
end
local function row(parent)
 local b=CreateFrame("Button",nil,parent)
 b.bg=rect(b,0,0,578,53,S.idle)
 b.accent=rect(b,0,0,3,53,S.accent,"ARTWORK")
 b.pic=image(b,9,6,63,41)
 b.pic:SetTexCoord(.45,.95,0,1)
 rect(b,9,29,63,18,{.02,.05,.10,.90},"ARTWORK",2)
 b.range=text(b,9,29,63,18,"",12,gold,"CENTER")
 b.title=text(b,82,4,160,23,"",15)
 b.owner=text(b,82,27,160,20,"",12,muted)
 b.at=text(b,244,0,57,53,"",14,nil,"CENTER")
 b.icons={}
 for i=1,10 do b.icons[i]=image(b,324+((i-1)%5)*19,17,17,18) end
 b.size=text(b,421,0,56,53,"",14,nil,"CENTER")
 b.state=text(b,478,0,93,53,"",13,nil,"CENTER")
 b.cancel=button(b,485,11,85,31,L.CANCEL_SIGNUP,function()
  if U.tab~=2 or not G.s then return end
  local g=G.s.groups[b.id]
  if G.active(g) then U.cancelSignup(g,G.ownEntry(g)) end
 end,"danger")
 b.lockPost=U.lockedFeature(b,420,11,73,31,L.REPOST,"E2")
 b.cancelGroup=button(b,499,11,73,31,L.CANCEL_RUN,function()
  if U.tab==3 and G.s then U.cancelGroup(G.s.groups[b.id],true) end
 end,"danger")
 b.switch=text(b,481,0,93,53,L.SWITCH_CHAR,12,muted,"CENTER")
 b:SetScript("OnClick",function(self) U.id=self.id;G.refresh() end)
 b:SetScript("OnEnter",function(self)
  self.bg:SetColorTexture(unpack(S.hover))
  GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
  GameTooltip:SetText(self.tip)
  GameTooltip:Show()
 end)
 b:SetScript("OnLeave",function(self) self.bg:SetColorTexture(unpack(self.base));GameTooltip:Hide() end)
 return b
end
local function fillRow(b,g)
 local active=g.id==U.id
 b.id=g.id
 b.base=active and S.selected or S.idle
 b.bg:SetColorTexture(unpack(b.base))
 b.accent:SetShown(active)
 local d=G.dungeons[g.d]
 b.tip=d[1].."  #"..g.code.."  "..(G.historyLabel(g.status) or (g.review and L.REVIEW or L.FIRST))
 b.tip=b.tip.."\n"..d.suggest..L.GUIDE_ONLY
 b.range:SetText(d.range)
 b.pic:SetTexture(media.."scene"..d[3]..".tga")
 local level=g.finished and "" or G.levelText(g.leader,g.leaderLevel).."  "
 set(b.owner,L.LEADER_PREFIX..G.short(g.leader).."  "..level.."#"..g.code,muted)
 set(b.at,g.finished and G.format(g.finished,"%H:%M") or g.at==0 and L.NOW or G.format(g.at,"%H:%M"),g.at==0 and green or S.text)
 local rows,waiting,free=G.roster(g)
 local size=G.capacity(g.d)
 local host=U.tab==3 and G.mine(g) and not g.finished
 local controls=host and G.canManage(g)
 local allow=controls and G.feature("E2")
 if controls and allow and not b.repost then b.repost=U.repostButton(b,420,11,73,U.result) end
 if b.repost then b.repost:bind(controls and allow and g or nil) end
 b.lockPost:SetShown(controls and not allow or false)
 place(b.title,b,82,4,controls and 143 or 160,23)
 U.dungeonTitle(b.title,d[1],controls and 143 or 160,15)
 place(b.owner,b,82,27,controls and 143 or 160,20)
 place(b.at,b,controls and 225 or 244,0,controls and 51 or 57,53)
 for slot,icon in ipairs(b.icons) do
  icon:SetShown(slot<=size)
  if slot<=size then
   local y=size==5 and 17 or slot<=5 and 7 or 28
   W.place(icon,b,(controls and 278 or 324)+((slot-1)%5)*(controls and 16 or 19),y,controls and 15 or 17,18)
  end
 end
 local slot,n,missing=0,0,0
 for i=1,3 do
  local count=G.slots(g.cap,i)
  for j=1,count do slot=slot+1;roleIcon(b.icons[slot],i,j<=count-free[i]) end
  if free[i]>0 then n=n+1;missing=i end
 end
 set(b.size,#rows.." / "..size)
 local own=not g.finished and G.ownEntry(g)
 local mine=U.tab==2 and own
 local actor=host and g.owner or mine and own.actor
 b.cancel:SetShown(mine and own.actor==G.me or false)
 b.cancelGroup:SetShown(controls or false)
 b.switch:SetShown(not controls and actor and actor~=G.me or false)
 if mine or host then
  place(b.size,b,controls and 358 or 421,2,60,24)
  place(b.state,b,controls and 358 or 421,26,60,24)
  if mine then b.tip=b.tip..L.RUN_AS..G.gameName(own.name) end
  if controls and actor~=G.me then
   b.tip=b.tip..L.MANAGER_LINE:format(G.gameName(actor),G.gameName(G.me))
  elseif actor~=G.me then b.tip=b.tip..L.LOGIN_LINE:format(G.gameName(actor)) end
 else
  place(b.size,b,421,0,56,53)
  place(b.state,b,478,0,93,53)
 end
 if g.finished then set(b.state,G.historyLabel(g.status),g.status==G.historyCodes.DEPARTED and green or muted);return end
 if G.mine(g) then set(b.state,g.live and L.FORMING or L.MY_RUNS,gold)
 elseif own then
  local status=L.SIGNED_UP
  for _,e in ipairs(waiting) do if e.actor==own.actor then status=e.pending and L.PENDING or L.WAITLIST end end
  set(b.state,status,blue)
 elseif n==0 then set(b.state,L.FILLED,muted)
 elseif n==1 then set(b.state,L.NEED_ROLE:format(G.roles[missing]),roleColor[missing])
 else set(b.state,L.RECRUITING,green) end
end
local function noteIcon(parent,x,y)
 local icon=image(parent,x,y,15,15,"book")
 icon:SetVertexColor(unpack(gold))
 return icon
end
local function addSignupNote(note)
 if not note then return end
 GameTooltip:AddLine(L.SIGNUP_NOTE,unpack(gold))
 GameTooltip:AddLine(note,1,1,1,true)
end
local function member(parent,y)
 local b=place(CreateFrame("Button",nil,parent),parent,16,y,390,39)
 b.icon=image(b,0,10,18,18)
 b.role=text(b,24,0,43,39,"",13,muted)
 b.name=text(b,74,0,86,39)
 b.noteIcon=noteIcon(b,143,12)
 b.level=text(b,161,0,36,39,"",12,gold)
 b.class=text(b,199,0,48,39,"",12,muted)
 b.status=text(b,248,0,140,39,"",13,nil,"RIGHT")
 b.change=button(b,318,6,70,27,L.REASSIGN,function()
  local g=G.s and G.s.groups[U.id]
  if U.tab~=5 and G.active(g) and G.canManage(g) and b.e and not b.e.lead then U.approve(g,b.e) end
 end)
 rect(b,0,38,389,1,S.line)
 b:SetScript("OnClick",function(self)
  if self.invite then
   local g=G.s.groups[U.id]
   local name=self.e.name
   U.start(g,function()
    if G.live==g.id then
     for _,e in ipairs(G.roster(g)) do if e.name==name then U.result(G.invite(g,e));return end end
    end
   end)
  end
 end)
 b:SetScript("OnEnter",function(self)
  if not self.e then return end
  GameTooltip:SetOwner(self,"ANCHOR_LEFT")
  GameTooltip:SetText(G.gameName(self.e.name).."  "..(self.level:GetText() or ""))
  addSignupNote(self.e.signupNote)
  if self.invite then GameTooltip:AddLine(L.INVITE_HINT) end
  GameTooltip:Show()
 end)
 b:SetScript("OnLeave",function() GameTooltip:Hide() end)
 return b
end
local function fillMember(b,g,r,e)
 b.e=e
 local noted=e~=nil and e.signupNote~=nil
 b.noteIcon:SetShown(noted)
 b.name:SetWidth(noted and 67 or 86)
 roleIcon(b.icon,r,e~=nil)
 b.role:SetText(G.roles[r])
 b.invite=false
 local flexible=e and not e.lead and not g.finished and G.canManage(g) and e.jobs and #e.jobs>1 and not G.busy(e,g)
 b.change:SetShown(not not flexible)
 b.status:SetWidth(flexible and 64 or 140)
 b.level:SetText(e and not g.finished and G.levelText(e.name,e.level) or "")
 if not e then
  set(b.name,L.WAIT_SIGNUP,muted);b.class:SetText("");set(b.status,L.ONE_OPEN,muted)
  return
 end
 local m=G.members[e.name] or G.s.alts[e.name] or {}
 local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.file]
 set(b.name,G.short(e.name),color and {color.r,color.g,color.b})
 b.class:SetText(m.class or "")
 if g.finished then
  set(b.status,e.lead and L.LEADER or G.localCharacter(e.name) and L.MY_CHARACTERS or L.MEMBER,e.lead and gold or muted)
  return
 end
 if e.lead then set(b.status,L.LEADER,gold)
 elseif G.live==g.id and G.party[e.name] then set(b.status,L.IN_PARTY,blue)
 elseif G.busy(e,g) then set(b.status,L.IN_OTHER_GROUP,gold)
 elseif (G.invites[e.name] or 0)>G.now() then set(b.status,L.INVITE_PENDING,gold)
 elseif m.online==false then set(b.status,L.OFFLINE,muted)
 else
  b.invite=G.canManage(g) and e.name~=G.me
  local status=(m.online and L.ONLINE or L.UNKNOWN)..(b.invite and L.INVITE_SUFFIX or "")
  set(b.status,flexible and b.invite and L.CLICK_INVITE or status,m.online and green or muted)
 end
end
local function pendingRow(p)
 local b=CreateFrame("Frame",nil,p)
 b.info=text(b,7,0,468,33)
 b.noteIcon=noteIcon(b,7,9)
 b:SetScript("OnEnter",function(self)
  if not self.note then return end
  GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
  GameTooltip:SetText(G.gameName(self.nameText))
  addSignupNote(self.note)
  GameTooltip:Show()
 end)
 b:SetScript("OnLeave",function() GameTooltip:Hide() end)
 b.accept=button(b,480,4,86,25,L.VIEW,function() b.action() end)
 return b
end
local function renderReview(g,y,waiting,manage)
 local n=0
 local function add(info,action,entry)
  n=n+1
  local b=U.review[n] or pendingRow(U.page.content)
  U.review[n]=b
  b.action=action
  b.accept:SetShown(action~=nil)
  b.note,b.nameText=entry and entry.signupNote,entry and entry.name
  b.noteIcon:SetShown(b.note~=nil)
  b:EnableMouse(b.note~=nil)
  local x=b.note and 29 or 7
  place(b.info,b,x,0,(manage and 475 or 568)-x,33)
  b.info:SetText(info)
  place(b,U.page.content,0,y,578,34):Show()
  y=y+34
 end
 for code,req in pairs(manage and G.feature("E3") and G.s.inbox or {}) do
  if req.leader==G.me and req.expires>G.now() then
   local request=req
   add(L.DC_RUN..code.."  "..G.dungeons[req.d][1],function() U.claim(request) end)
  end
 end
 for _,e in ipairs(waiting) do
  if manage or e.signupNote then
   local entry=e
   local status=G.busy(e,g) and L.BUSY_SUFFIX or ""
   local action=manage and G.canManage(g) and function() U.approve(g,entry) end or nil
   add((e.dc and L.DC_PENDING or e.pending and L.PENDING or L.WAITLIST).."    "..G.short(e.name).."  "..G.levelText(e.name,e.level).."    "..G.roleText(e.jobs)..status,action,entry)
  end
 end
 if n==0 then place(U.noPending,U.page.content,10,y,550,30):Show();y=y+32 end
 return y
end
function G.draw()
 U.plusVersion:SetText("Plus "..G.plusVersion())
 U.waiting:SetShown(not G.s)
 U.main:SetShown(G.s~=nil)
 if not G.s then
  U.reason:SetText(G.identityReason or L.LOADING_GUILD)
  return
 end
 local history=U.tab==5
 drawVersions()
 U.refreshApprovalNote()
 local advanced=G.feature("G2")
 local filters=not history or advanced
 U.search:SetShown(filters);U.searchIcon:SetShown(filters);U.whenFilter:SetShown(filters)
 U.placeholder:SetShown(filters and U.search:GetText()=="")
 U.roleFilter:SetShown(not history)
 U.lockSearch:SetShown(not filters);U.lockWhen:SetShown(not filters)
 U.plusButton:SetShown(not history)
 U.plusButton.label:SetText(advanced and L.PLUS_ENABLED or L.PLUS_ONLY)
 U.plusButton.label:SetTextColor(unpack(advanced and gold or blue))
 U.historyLabel:SetShown(history)
 U.clearHistory:SetShown(history and #G.list(5,"",1,1)>0)
 local list=G.list(U.tab,U.q,U.when,U.role)
 local g,head,y=nil,0,2
 for _,v in ipairs(list) do if v.id==U.id then g=v end end
 g=g or list[1]
 U.id=g and g.id
 for _,pool in ipairs({U.rows,U.headers,U.review}) do for _,b in ipairs(pool) do b:Hide() end end
 U.noPending:Hide()
 local function heading(t,c)
  head=head+1
  local o=U.headers[head] or text(U.page.content,0,0,570,30)
  U.headers[head]=o
  place(o,U.page.content,4,y,570,30):Show()
  set(o,t,c)
  y=y+30
 end
 local last
 for i,v in ipairs(list) do
  local day=v.finished and G.format(v.finished,"%m/%d") or v.at==0 and L.IMMEDIATE or G.format(v.at,"%m/%d")
  if day~=last then
   local label=day
   if day==G.format(G.now(),"%m/%d") then label=L.TODAY..day
   elseif day==G.format(G.now()+86400,"%m/%d") then label=L.TOMORROW..day end
   heading(label,v.at==0 and green or blue);last=day
  end
  local b=U.rows[i] or row(U.page.content)
  U.rows[i]=b
  place(b,U.page.content,0,y,578,53):Show()
  fillRow(b,v);y=y+55
 end
 if not g then heading(history and L.NO_HISTORY or L.NO_GROUPS,muted) end
 local rows,waiting,free
 if g then rows,waiting,free=G.roster(g) end
 local manage=U.tab==3
 local noted=false
 for _,e in ipairs(waiting or {}) do if e.signupNote then noted=true;break end end
 if manage or noted then
  y=y+12
  heading((manage and L.APPLICANTS or L.WAITING_NOTES)..(g and "    #"..g.code.."  "..G.dungeons[g.d][1] or ""),gold)
  y=renderReview(g,y,waiting or {},manage)
 end
 U.page:SetContentHeight(y+8)
 U.info:SetText(G.demo and L.DEMO_BANNER or
  (G.serverClock and L.SERVER_TIME or L.LOCAL_TIME)..G.format(G.now()).."     "..G.guild.."     "..(G.ready and not G.syncError and L.SYNC_OK or L.SYNC_PROBLEM))
 U.panel:SetShown(g~=nil);U.empty:SetShown(not g)
 if not g then return end
 local d=G.dungeons[g.d]
 U.scene:SetTexture(media.."scene"..d[3]..".tga")
 U.dungeonTitle(U.title,d[1],262,23)
 U.range:SetText(d.suggest)
 set(U.time,(g.at==0 and L.IMMEDIATE or G.format(g.at)).."    #"..g.code,g.at==0 and green or gold)
 local size=G.capacity(g.d)
 U.by:SetText(G.short(g.leader).."  "..G.levelText(g.leader,g.leaderLevel).."   ·   "..(g.review and L.REVIEW or L.FIRST).."   ·   "..L.DUNGEON_SIZE:format(size))
 local hasNote=U.note:display(g.note)
 if U.hasNote~=hasNote then
  U.hasNote=hasNote
  local height=hasNote and 110 or 143
  local inset=(143-height)/286
  U.scene:SetTexCoord(0,1,inset,1-inset)
  U.scene:SetHeight(height)
  U.shade:SetHeight(height)
  place(U.title,U.panel,18,height-79,262,39)
  place(U.levelBadge,U.panel,286,height-74,124,29)
  place(U.by,U.panel,18,height-39,401,26)
  U.noNote:SetShown(not hasNote)
 end
 U.cleanup:Hide()
 U.lockCleanup:Hide()
 if U.rosterID~=g.id or size==5 or (history and #rows<=5) then U.rosterPage=1 end
 U.rosterID=g.id
 local pages=size==10 and (not history or #rows>5)
 U.count:SetWidth(pages and 147 or 195)
 W.place(U.wait,U.panel,pages and 264 or 210,200,pages and 141 or 195,33)
 for i,b in ipairs(U.rosterTabs) do
  b:SetShown(pages)
  b:highlight(i==U.rosterPage)
 end
 for i,b in ipairs(U.members) do
  b:SetShown(i<=size and math.ceil(i/5)==U.rosterPage)
 end
 U.convert:Hide();U.hint:Show()
 if history then
  set(U.time,G.format(g.finished).."    #"..g.code.."    "..G.historyLabel(g.status),gold)
  U.by:SetText(G.short(g.leader).."   ·   "..(G.mine(g) and L.MY_RUNS or L.ATTENDED))
  U.count:SetText((g.status==G.historyCodes.DEPARTED and L.FINAL_ROSTER or L.AT_CLOSE).."   "..#rows.." / "..size)
  U.wait:SetText(g.at==0 and L.IMMEDIATE or L.ORIGINAL_TIME..G.format(g.at))
  for i,b in ipairs(U.members) do
   local e=rows[i]
   if e then fillMember(b,g,e.role,e) else b.invite=false;b.e=nil;b:Hide() end
  end
  U.hint:SetText(L.PERSONAL_ONLY)
  U.untilText:SetText(G.format(g.finished+G.historyLifetime)..L.REMOVED)
  for _,b in pairs(U.actions) do b:Hide() end
  local linked=g.owner==G.me and G.s.calendarLinks[g.id]~=nil
  local cleanup=linked and G.feature("G6")
  U.cleanup:SetShown(cleanup or false)
  U.lockCleanup:SetShown(linked and not cleanup or false)
  return
 end
 U.count:SetText(L.ROSTER..#rows.." / "..size)
 local n=0
 for _,e in ipairs(waiting) do if e.pending then n=n+1 end end
 U.wait:SetText(L.PENDING_COUNT:format(n,#waiting-n))
 local j=0
 for r=1,3 do
  for _,e in ipairs(rows) do if e.role==r then j=j+1;fillMember(U.members[j],g,r,e) end end
  for k=1,free[r] do j=j+1;fillMember(U.members[j],g,r,nil) end
 end
 local mine=G.mine(g)
 U.untilText:SetText(G.format(G.expiry(g))..L.DEADLINE)
 local controls=mine and G.canManage(g)
 local calendar=g.owner==G.me and not g.live and G.calendarStatus(g)
 if mine and not controls then calendar=L.LOGIN_OWNER..G.short(g.owner)
 elseif controls and G.live==g.id and not G.canDepart(g) then calendar=L.DEPART_AS:format(G.short(g.leader)) end
 U.hint:SetText(calendar or mine and L.INVITE_TIP or g.review and L.APPROVAL_RULE or L.ORDER_RULE)
 if size==10 and G.live==g.id and controls and G.grouped and not G.raid and not G.demo then
  U.hint:Hide();U.convert:Show()
 end
 local key
 if not mine then key=G.ownEntry(g) and "signed" or #rows==size and "wait" or "join"
 elseif U.tab~=3 then key="details"
 elseif controls and G.live~=g.id then key="start"
 elseif controls and G.canDepart(g) then key="live" end
 for k,b in pairs(U.actions) do b:SetShown(k==key or k=="manage" and controls and U.tab==3 or false) end
end
function U.select(tab,id)
 if tab==5 and G.s then G.clean() end
 U.tab,U.id,U.q,U.when,U.role=tab,id,"",1,1
 W.hideMenu()
 W.refresh(U.main)
 U.page:ScrollTo(0)
 G.refresh()
end
local function confirmClearHistory()
 if G.locked() or U.tab~=5 or not G.s then return end
 local state=G.s
 local records=G.list(5,"",1,1)
 if #records==0 then return G.refresh() end
 local message=G.demo and L.CLEAR_DEMO or G.feature("H5") and L.CLEAR_ACCOUNT or L.CLEAR_CURRENT
 message=message..L.CLEAR_EFFECT
 for _,h in ipairs(records) do
  if state.calendarLinks[h.id] then
   message=message..L.KEEP_CALENDAR
   break
  end
 end
 W.confirm(L.CLEAR_TITLE:format(#records),message,L.CONFIRM_CLEAR,function()
  if U.tab~=5 or not G.window:IsShown() then return end
  local count=G.clearHistory(state,records)
  if not count then return end
  U.select(5)
  G.say((G.demo and L.CLEARED_DEMO or L.CLEARED):format(count))
 end,true)
end
function U.start(g,after)
 if G.locked() or not G.active(g) or not G.canManage(g) or G.s.groups[g.id]~=g then return G.say(L.USE_ORGANIZER) end
 local function run()
  if G.s.groups[g.id]~=g then return end
  local msg=G.gather(g)
  if msg then return G.say(msg) end
  if after then after() end
 end
 if G.live and G.live~=g.id then
  W.confirm(L.SWITCH_GROUP,L.SWITCH_TO..G.dungeons[g.d][1].." #"..g.code..L.SWITCH_EFFECT,L.SWITCH,function() after=nil;run() end)
 elseif G.live==g.id and after then after()
 else run() end
end

local function buildContents(f)
 U.tabs=W.tabs(f,225,2,{L.ALL_RUNS,L.MY_SIGNUPS,L.MY_RUNS,L.MY_CHARACTERS,L.HISTORY},
  function(k) if k==4 then U.characters() else U.select(k) end end,{"grid","book","flag","user","day"},101)
 W.bind(f,function()
  for i,tab in ipairs(U.tabs) do tab:paint(U.tab==i) end
 end)
 U.settingsButton=button(f,870,15,106,28,L.ALERT_SETTINGS,function() U.settings() end,nil,"bell")
 U.update=place(CreateFrame("Frame",nil,f),f,754,7,105,43)
 U.update:Hide()
 rect(U.update,0,0,105,43,S.normal)
 rect(U.update,0,0,3,43,gold,"ARTWORK")
 text(U.update,4,1,99,21,L.UPDATE,14,gold,"CENTER")
 U.update.label=text(U.update,4,21,99,20,"",12,S.text,"CENTER")
 U.update:EnableMouse(true)
 U.update:SetScript("OnEnter",function(self)
  local newer=G.newerVersion()
  if not newer then return end
  GameTooltip:SetOwner(self,"ANCHOR_LEFT")
  GameTooltip:SetText(L.UPDATE_TITLE,unpack(gold))
  GameTooltip:AddLine(L.LOADED_VERSION..G.version,unpack(blue))
  GameTooltip:AddLine(L.NEWEST_VERSION..newer,unpack(gold))
  GameTooltip:AddLine(L.UPDATE_HELP,unpack(S.text))
  GameTooltip:Show()
 end)
 U.update:SetScript("OnLeave",function() GameTooltip:Hide() end)
 U.searchIcon=image(f,19,77,19,19,"search");U.searchIcon:SetVertexColor(unpack(gold))
 U.plusButton=button(f,733,70,140,34,L.PLUS_ONLY,function() U.editions() end,nil,"crown")
 local search=W.input(f,45,72,215,29,function(v)
  U.q=v
  if U.page then U.page:ScrollTo(0);G.refresh() end
 end)
 U.search=search
 search:SetMaxLetters(40)
 W.bind(f,function() if search:GetText()~=U.q then search:SetText(U.q) end end)
 U.placeholder=text(search,8,0,200,29,L.SEARCH,13,muted)
 search:HookScript("OnTextChanged",function(self) U.placeholder:SetShown(self:GetText()=="") end)
 for i,values in ipairs({{L.ALL_TIMES,L.IMMEDIATE,L.SCHEDULED},{L.ALL_ROLES_FILTER,L.NEED_TANK,L.NEED_HEAL,L.NEED_DPS}}) do
  local key=i==1 and "when" or "role"
  local items={}
  for k,name in ipairs(values) do items[k]={key=k,label=name} end
  U[key.."Filter"]=W.picker(f,273+(i-1)*140,72,128,items,function() return U[key] end,
   function(v) U[key]=v;U.page:ScrollTo(0);G.refresh() end)
 end
 U.lockSearch=U.lockedFeature(f,19,72,241,29,L.SEARCH,"G2")
 U.lockWhen=U.lockedFeature(f,273,72,128,29,L.ALL_TIMES,"G2")
 U.createButton=button(f,888,70,134,34,L.CREATE,function() U.edit() end,true,"join")
 U.historyLabel=text(f,415,72,255,29,L.HISTORY_RANGE,13,gold)
 U.clearHistory=button(f,739,72,134,30,L.CLEAR_HISTORY,confirmClearHistory,"danger")
 rect(f,1,115,1038,1,S.line)
 rect(f,608,116,1,516,S.line)
 U.page=W.scroller(f,14,117,588,511)
 U.noPending=text(U.page.content,10,0,550,30,L.NO_PENDING,13,muted)
 U.empty=place(CreateFrame("Frame",nil,f),f,610,117,427,511)
 text(U.empty,0,165,427,37,L.NO_SELECTION,16,muted,"CENTER")
 button(U.empty,135,214,150,32,L.BROWSE,function() U.select(1) end)
 local p=place(CreateFrame("Frame",nil,f),f,610,117,428,512)
 U.panel=p
 rect(p,0,0,428,512,S.detail)
 U.scene=image(p,0,0,428,143)
 U.shade=rect(p,0,0,428,143,{.015,.045,.10,.46},"ARTWORK")
 U.time=text(p,18,7,370,26,"",14,gold)
 U.title=text(p,18,64,262,39,"",23)
 U.levelBadge=place(CreateFrame("Frame",nil,p),p,286,69,124,29)
 rect(U.levelBadge,0,0,124,29,{.02,.05,.10,.88})
 U.range=text(U.levelBadge,0,0,124,29,"",15,gold,"CENTER")
 U.by=text(p,18,104,401,26)
 U.note=U.noteBlock(p,16,119,389)
 U.noNote=text(p,16,149,389,43,L.NO_NOTE,13,muted)
 U.count=text(p,16,200,195,33,"",15)
 U.wait=text(p,210,200,195,33,"",13,muted,"RIGHT")
 U.rosterTabs={}
 for i,label in ipairs({"1–5","6–10"}) do
  local page=i
  U.rosterTabs[i]=button(p,158+(i-1)*53,204,50,25,label,function() U.rosterPage=page;G.refresh() end)
 end
 for j=1,10 do U.members[j]=member(p,233+((j-1)%5)*39) end
 U.hint=text(p,16,431,197,30,"",13,muted)
 U.convert=button(p,16,432,134,27,L.CONVERT,function()
  local g=G.s and G.s.groups[U.id]
  if not G.active(g) then return end
  W.confirm(L.CONVERT_TITLE,L.CONVERT_QUESTION,L.CONVERT,function()
   U.result(G.convertRaid(g))
  end)
 end)
 U.untilText=text(p,210,431,195,30,"",13,muted,"RIGHT")
 U.actions={}
 local function action(k,t,fn,w,x)
  U.actions[k]=button(p,x or 16,463,w or 389,36,t,function()
   local g=G.s.groups[U.id]
   if G.active(g) then fn(g) else G.refresh() end
  end,k~="manage")
 end
 action("join",L.JOIN_GROUP,function(g) U.signup(g) end)
 action("wait",L.WAIT_JOIN,function(g) U.signup(g) end)
 action("signed",L.MANAGE_SIGNUP,function(g) U.signup(g) end)
 action("start",L.FORM,U.start,236)
 action("live",L.DEPART,function(g) U.depart(g) end,236)
 local function stageTip(b,message)
  b:HookScript("OnEnter",function(self)
   GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
   GameTooltip:SetText(message,unpack(S.text))
   GameTooltip:Show()
  end)
  b:HookScript("OnLeave",function() GameTooltip:Hide() end)
  b:HookScript("OnClick",function() GameTooltip:Hide() end)
 end
 stageTip(U.actions.start,L.FORM_TIP)
 stageTip(U.actions.live,L.DEPART_TIP)
 U.lockCleanup=U.lockedFeature(p,16,463,389,36,L.CLEAR_EVENT,"G6")
 U.cleanup=button(p,16,463,389,36,L.CLEAR_EVENT,function()
  if U.tab==5 and G.s.history[U.id] then G.cleanupCalendar(G.s.history[U.id]) end
 end)
 action("manage",L.MANAGE,function(g) U.manage(g) end,143,262)
 action("details",L.REVIEW_MANAGE,function(g) U.select(3,g.id) end)
 rect(f,1,632,1038,1,S.line)
 U.mark=W.brand(f,16,639,24)
 U.info=text(f,49,633,602,36,"",12,muted)
 U.versions=button(f,660,638,226,24,"",function()
  GameTooltip:Hide()
  U.showVersions()
 end,nil,"user")
 U.versionSummary=U.versions.label
 U.versions:HookScript("OnEnter",versionTooltip)
 U.versions:HookScript("OnLeave",function() GameTooltip:Hide() end)
 button(f,902,638,120,24,L.SYNC_ROSTER,function() G.request(true) end)
 W.refresh(f)
end

function G.build()
 local f=CreateFrame("Frame","MooGrouperWindow",UIParent)
 G.window=f
 f:Hide()
 f:SetFrameStrata("HIGH")
 f:SetSize(1040,670)
 f:SetScale(math.min(1,(UIParent:GetWidth()-24)/1040,(UIParent:GetHeight()-24)/670))
 f:SetPoint("CENTER")
 f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true);f:RegisterForDrag("LeftButton")
 f:SetScript("OnDragStart",function(o) o:StartMoving() end)
 f:SetScript("OnDragStop",function(o) o:StopMovingOrSizing() end)
 f:SetScript("OnHide",function()
  if U.cover then U.cover:Hide() end
  if G.closeDialogs then G.closeDialogs() end
  if G.demo then G.exitPreview() end
 end)
 W.attach(f,{locked=G.locked,labels={empty=L.NO_RESULTS}})
 W.panel(f,57)
 U.badge=W.brand(f,14,6,46,"grouper")
 text(f,67,5,158,28,"Moo|cfffff1d6Grouper|r",18,gold)
 if G.testBuild then text(f,184,6,38,26,L.TEST,12,blue,"CENTER") end
 U.version=text(f,68,31,56,19,"v"..G.version,12,blue)
 W.rect(f,124,35,1,12,S.border)
 U.plusVersion=text(f,131,31,92,19,"Plus "..G.plusVersion(),12,muted)
 U.demoTag=text(f,755,6,119,43,L.DEMO,15,gold)
 U.demoTag:Hide()
 W.close(f,999,16)
 local wait=place(CreateFrame("Frame",nil,f),f,0,58,1040,612)
 U.waiting=wait
 W.brand(wait,476,119,88)
 U.reason=text(wait,80,227,880,36,"",20,gold,"CENTER")
 text(wait,80,273,880,26,L.WAIT_HELP,14,muted,"CENTER")
 U.retry=button(wait,375,334,138,36,L.RETRY,G.checkGuild,true)
 U.tryDemo=button(wait,527,334,138,36,L.OPEN_DEMO,G.preview)
 wait:Hide()
 U.main=place(CreateFrame("Frame",nil,f),f,0,0,1040,670)
 buildContents(U.main)
end
