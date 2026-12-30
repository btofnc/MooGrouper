local _,G=...
local L=G.L
local U,W=G.UI,G.MooWidgets
local S=W.colors
local text,button=W.text,W.button
local basic,advanced={},{}
local panels=basic
local function selectEdition()
 local target=G.plusStatus() and advanced or basic
 if panels~=target then
  G.closeDialogs()
  W.hideMenu()
  W.dismissConfirm()
  panels=target
 end
end
U.selectEdition=selectEdition
local icons={Edit="day",Signup="join",Manage="flag",Approval="book",Characters="user",Settings="gear",Versions="user",Announcement="flag",Departure="flag",CalendarDraft="day"}
function G.closeDialogs()
 for _,p in pairs(panels) do p:Hide() end
end
local function show(f,state)
 for _,o in pairs(panels) do o:Hide() end
 f.state=state
 f.err:SetText("")
 f:Show()
 W.refresh(f)
end
local function dialog(key,title,h,create)
 selectEdition()
 if panels[key] then return panels[key] end
 local suffix=(basic[key] or advanced[key]) and "_Alternate" or ""
 local f=CreateFrame("Frame","MooGrouper_"..key..suffix,G.window)
 panels[key]=f
 f.state={}
 f:Hide();f:SetSize(482,h);f:SetPoint("CENTER",G.window,"CENTER")
 f:SetFrameStrata("DIALOG")
 f:EnableMouse(true)
 W.panel(f,42)
 f.icon=W.image(f,16,11,20,20,icons[key])
 f.icon:SetVertexColor(unpack(S.gold))
 f.title=text(f,46,5,390,32,title,17,S.gold)
 f.err=text(f,18,h-76,450,27,"",13,S.danger)
 W.close(f,444,8)
 f:SetScript("OnShow",function()
  U.cover:Show()
  W.escapeTarget(f)
 end)
 f:SetScript("OnHide",function()
  W.hideMenu()
  U.cover:Hide()
  W.escapeTarget(G.window:IsShown() and G.window or nil)
 end)
 create(f)
 return f
end
local function cover()
 if U.cover then return end
 local c=CreateFrame("Frame",nil,G.window)
 c:SetAllPoints(G.window)
 c:SetFrameStrata("HIGH")
 c:SetFrameLevel(G.window:GetFrameLevel()+80)
 c:EnableMouse(true)
 c:Hide()
 local shade=c:CreateTexture(nil,"BACKGROUND")
 shade:SetColorTexture(0,0,.03,.61)
 shade:SetAllPoints()
 U.cover=c
end
local function done(f,msg)
 if msg then f.err:SetText(msg) else f:Hide();G.refresh() end
end
function U.copyAnnouncement(draft)
 cover()
 local f=dialog("Announcement",L.DRAFT_TITLE,194,function(p)
  text(p,18,45,446,26,L.DRAFT_HELP,14,S.blue)
  p.body=W.input(p,18,79,446,31)
  button(p,348,148,116,32,L.CLOSE,function() p:Hide() end,true)
 end)
 show(f,{})
 f.body:SetText(draft)
 f.body:SetFocus()
 f.body:HighlightText()
end
local function action(f,label,fn)
 local y=f:GetHeight()-46
 local cancel=button(f,237,y,102,32,L.CANCEL,function() f:Hide() end)
 return button(f,348,y,116,32,label,function() fn(f.state) end,true),cancel
end
function U.closeCalendarDraft(code)
 local f=panels.CalendarDraft
 if f and f.state.code==code then f:Hide() end
end
function U.calendarDraft(draft,verify)
 G.runPlus("draftPanel",{G,cover,dialog,text,button,W,S,action,done,show},draft,verify)
end
local function altList()
 local ok,items=G.runPlus("altsList",G)
 return ok and items or {}
end
function U.refreshCharacters()
 selectEdition()
 for _,key in ipairs({"Edit","Signup","Characters"}) do
  local f=panels[key]
  if f and f:IsShown() then
   if f.dungeon then f.dungeon:refreshLevel() end
   (f.leader or f.character):refresh()
   if f.refreshRange then f.refreshRange() end
  end
 end
end
local function choice(f,y,label,items,key)
 text(f,20,y,115,30,label)
 if (key=="name" or key=="leader") and not G.feature("C1") then
  local t=text(f,158,y,180,30,"",14,S.blue)
  U.lockedFeature(f,344,y,114,30,key=="name" and L.ALT_SIGNUP or L.CHOOSE_ALT,key=="name" and "C3" or "C1")
  function t:refresh() local id=f.state[key] or G.me;self:SetText(G.short(id).."   ·   "..G.levelText(id).."   "..((G.s.alts[id] or {}).class or "")) end
  W.bind(f,function() t:refresh() end)
  return t
 end
 return W.picker(f,158,y,300,items,function() return f.state[key] end,
  function(v) f.state[key]=v end,true)
end
local function clone(g)
 local c={}
 for k,v in pairs(g) do c[k]=v end
 return c
end
local weekdays={L.SUN,L.MON,L.TUE,L.WED,L.THU,L.FRI,L.SAT}
local function earliest()
 local now=G.now()
 return G.timeParts(now-now%60+60)
end
local function monthIndex(p) return p.year*12+p.month-1 end
local function minimum(p,key)
 local first=earliest()
 local same=monthIndex(p)==monthIndex(first)
 if key=="day" then return same and first.day or 1 end
 if not same or p.day~=first.day then return 0 end
 if key=="hour" then return first.hour end
 return p.hour==first.hour and first.min or 0
end
local function timePicker(f)
 local row=W.place(CreateFrame("Frame",nil,f),f,20,123,438,30)
 f.dateRow=row
 text(row,0,0,38,29,L.MEET,14)
 f.monthLabel=text(row,62,0,72,29,"",14,S.gold,"CENTER")
 local function refresh()
  local p=f.state.slot
  f.monthLabel:SetText(("%04d/%02d"):format(p.year,p.month))
  f.prevMonth:SetShown(monthIndex(p)>monthIndex(earliest()))
  f.nextMonth:SetShown(p.year<2099 or p.month<12)
  W.refresh(row)
 end
 local function selectPart(key,value)
  local p=f.state.slot
  if key=="month" then
   local idx=monthIndex(p)+value
   if idx<monthIndex(earliest()) or idx>=2100*12 then return end
   p.year,p.month=math.floor(idx/12),idx%12+1
  else
   p[key]=value
  end
  p.day=math.max(minimum(p,"day"),math.min(p.day,G.monthDays(p.year,p.month)))
  p.hour=math.max(p.hour,minimum(p,"hour"))
  p.min=math.max(p.min,minimum(p,"min"))
  f.state.reselect=nil
  f.err:SetText("")
  refresh()
 end
 f.prevMonth=button(row,37,1,25,27,"<",function() selectPart("month",-1) end)
 f.nextMonth=button(row,134,1,25,27,">",function() selectPart("month",1) end)
 local function field(key,x,width,last,unit)
  return W.picker(row,x,0,width,function()
   local p=f.state.slot
   local items={}
   local limit=last or G.monthDays(p.year,p.month)
   if monthIndex(p)<monthIndex(earliest()) then return items end
   for n=minimum(p,key),limit do
    local label=("%02d"):format(n)..unit
    if key=="day" then
     local noon=G.timeAt(p.year,p.month,n,12,0)
     if noon then label=label.." ("..weekdays[G.timeParts(noon).wday]..")" end
    end
    items[#items+1]={key=n,label=label}
   end
   return items
  end,function() return f.state.slot[key] end,function(n) selectPart(key,n) end,false,f)
 end
 f.day=field("day",164,96,nil,"")
 f.hour=field("hour",265,84,23,L.HOUR)
 f.minute=field("min",354,84,59,L.MINUTE)
 f.refreshTime=refresh
end
local function createEditor(f)
 text(f,20,50,86,30,L.DUNGEON)
 f.dungeon=U.dungeonPicker(f)
 f.dungeon.write=function(d)
  local s=f.state
  if G.capacity(s.d)~=G.capacity(d) then
   s.bySize[G.capacity(s.d)]=s.n
   local cap=G.defaultCap(d)
   s.n=s.bySize[G.capacity(d)] or {G.slots(cap,1),G.slots(cap,2),G.slots(cap,3)}
  end
  s.d=d
  f.err:SetText("")
  f.changed()
 end
 f.modes=W.segments(f,87,L.WHEN,{L.IMMEDIATE,L.SCHEDULED},"mode")
 timePicker(f)
 f.leader=choice(f,163,L.LEADER_CHAR,altList,"leader")
 W.segments(f,201,L.MY_ROLE,G.roles,"role")
 f.total=text(f,20,243,433,25,"",14,S.blue)
 f.numbers={}
 for i=1,3 do
  local r,x=i,19+(i-1)*149
  text(f,x,275,47,28,G.roles[i],13)
  f.numbers[i]=text(f,x+73,275,32,28,"",15,nil,"CENTER")
  local function step(d)
   local a=f.state.n
   a[r]=math.max(0,math.min(G.capacity(f.state.d),a[r]+d))
   f.changed()
  end
  button(f,x+46,275,27,28,"-",function() step(-1) end)
  button(f,x+105,275,27,28,"+",function() step(1) end)
 end
 W.segments(f,319,L.POLICY,{L.FIRST,L.REVIEW},"policy")
 f.note=W.field(f,357,L.NOTE,"note",300)
 f.note:SetMaxBytes(78)
 f.post=W.check(f,20,396,430,L.POST_ON_CREATE,function() return f.state.post end,function(v) f.state.post=v end)
 f.basicHint=U.lockedFeature(f,18,429,446,30,L.CALENDAR_DRAFT,"G4")
 f.calendar=W.check(f,20,429,440,L.CALENDAR_DRAFT,
  function() return f.state.publish end,function(v) f.state.publish=v;f.changed() end)
 f.calendarHint=text(f,20,429,440,30,"",13,S.muted)
 function f.changed()
  local s=f.state
  f.dateRow:SetShown(s.mode==2)
  if s.mode==2 then f.refreshTime() end
  if s.reselect then f.err:SetText(s.mode==2 and L.START_PASSED or "") end
  f.post:SetShown(not s.original)
  f.basicHint:SetShown(not G.feature("G4") and s.mode==2)
  local linked=s.original and G.s.calendarLinks[s.original.id]
  local other=s.original and s.original.owner~=G.me
  local canPublish=not other and G.feature("G4") and s.mode==2 and not G.demo and not linked
  f.calendar:SetShown(canPublish)
  f.calendarHint:SetShown(G.feature("G4") and not canPublish)
  f.calendarHint:SetText(other and L.CALENDAR_OWNER or G.demo and L.DEMO_CALENDAR or linked and L.CALENDAR_LINKED
   or L.CALENDAR_SCHEDULE_ONLY)
  f.save.label:SetText(canPublish and s.publish and L.SAVE_DRAFT or L.SAVE)
  local total=0
  for r,n in ipairs(s.n) do total=total+n;f.numbers[r]:SetText(tostring(n)) end
  local size=G.capacity(s.d)
  f.total:SetText(L.COMPOSITION..total.." / "..size..L.INCL_LEADER)
  f.total:SetTextColor(unpack(total==size and S.blue or S.danger))
 end
 f.save=action(f,L.SAVE,function(s)
  if s.original and G.s.groups[s.original.id]~=s.original then return done(f,L.GROUP_CHANGED) end
  local g=s.original and clone(s.original) or {owner=G.me}
  g.at=0
  if s.mode==2 then
   local p=s.slot
   g.at=G.timeAt(p.year,p.month,p.day,p.hour,p.min)
   if s.reselect or not g.at or g.at<=G.now() then
    s.reselect=true
    s.slot=earliest()
    f.refreshTime()
    return done(f,L.INVALID_START)
   end
  end
  g.d,g.leader,g.role,g.cap,g.review,g.note=s.d,s.leader,s.role,("%X%X%X"):format(unpack(s.n)),s.policy==2,f.note:GetText()
  local why=G.save(g)
  if why then return done(f,why) end
  f:Hide()
  U.select(3,g.id)
  if s.post and not s.original then U.result(G.announce(g)) end
  if g.owner==G.me and G.feature("G4") and s.mode==2 and s.publish and not G.demo and not G.s.calendarLinks[g.id] then
   if panels.Announcement and panels.Announcement:IsShown() then
    G.say(L.COPY_FIRST)
   else G.calendarDraft(g) end
  end
 end)
end
function U.edit(g)
 if g and (not G.canManage(g) or G.s.groups[g.id]~=g or not G.active(g) or G.locked()) then return G.say(L.USE_OWNER) end
 cover()
 local f=dialog("Edit",L.CREATE,548,createEditor)
 local default=G.feature("C1") and G.s.default
 local at=g and g.at or 0
 local cap=g and g.cap or "113"
 local now=G.now()
 local s={original=g,d=g and g.d,mode=at>0 and 2 or 1,slot=G.timeParts(at>now and at or now+3600),
  reselect=at>0 and at<=now,
  leader=g and g.leader or (default and G.s.alts[default] and default or G.me),role=g and g.role or 3,
  n={G.slots(cap,1),G.slots(cap,2),G.slots(cap,3)},bySize={},
  policy=g and g.review and 2 or 1,note=g and g.note or "",post=not g and not G.demo,
  publish=false}
 show(f,s)
 f.title:SetText(g and L.EDIT_CODE..g.code or L.CREATE)
 f.changed()
end
function U.cancelSignup(g,entry)
 -- Pin the original signup, independent of the selected row and any
 -- unsaved character changes in the management dialog.
 local function current()
  return G.s and G.s.groups[g.id]==g and G.active(g) and entry and G.ownEntry(g)==entry
 end
 if not current() then return G.say(L.SIGNUP_CHANGED) end
 if entry.actor~=G.me then return G.say(L.LOGIN_AS:format(G.gameName(entry.actor))) end
 local title=G.dungeons[g.d][1].."  #"..g.code
 local when=g.at==0 and L.IMMEDIATE or G.format(g.at)
 local message=title.."  ·  "..when..L.RUN_AS..G.gameName(entry.name)..L.REJOIN_QUEUE
 W.confirm(L.WITHDRAW_PROMPT,message,L.WITHDRAW,function()
  if G.locked() then return end
  if not current() then return G.say(L.WITHDRAW_STALE) end
  local why=G.submit(g,entry.name,"")
  if why then return G.say(why) end
  if not G.demo then G.say(L.WITHDRAWN..title.."  ·  "..G.gameName(entry.name)) end
 end,true)
end
-- Manual job selection is shared. The all-jobs shortcut requires Plus.
function U.signup(g)
 cover()
 local f=dialog("Signup",L.JOIN_GROUP,404,function(p)
  p.summary=text(p,18,47,446,30,"",15,S.blue)
  p.character=choice(p,82,L.PLAY_AS,altList,"name")
  p.range=text(p,173,5,260,32,"",14,S.gold,"RIGHT")
  function p.refreshRange()
   local d=G.dungeons[p.state.group.d]
   local level=G.levelFor(p.state.name)
   local hint=level and (level<d.low and L.BELOW_RANGE or level>d.high and L.ABOVE_RANGE or L.LEVEL_MATCH)
   p.range:SetText(d.suggest..(hint and "  ·  "..hint or ""))
   p.range:SetTextColor(unpack(level and level>=d.low and level<=d.high and S.green or S.gold))
  end
  p.character.write=function(name) p.state.name=name;p.refreshRange() end
  W.bind(p,p.refreshRange)
  W.rect(p,18,123,446,1,S.line)
  p.policy=text(p,18,132,110,30,"",15,S.gold)
  p.rule=text(p,116,132,229,30,"",14,S.muted)
  p.status=text(p,18,235,446,27,"",14,S.blue)
  text(p,18,264,123,24,L.SIGNUP_NOTE,14,S.gold)
  text(p,141,264,323,24,L.SIGNUP_NOTE_HINT:format(G.signupNoteLimit),13,S.muted,"RIGHT")
  p.signupNote=W.input(p,18,291,446,30)
  p.signupNote:SetMaxLetters(G.signupNoteLimit)
  p.note=U.noteBlock(p,18,331,446)
  p.roles={}
  local function refresh()
   local s=p.state
   local review=s.group.review
   local _,_,free=G.roster(s.group)
   p.policy:SetText(review and L.REVIEW or L.FIRST_COME)
   p.rule:SetText(review and L.MULTI_HINT or L.SINGLE_HINT)
   local shortcut=review and G.feature("I6")
   p.all:SetShown(shortcut or false)
   p.lockAll:SetShown(review and not shortcut or false)
   p.all:highlight(#s.jobs==3)
   for i,b in ipairs(p.roles) do
    local selected=s.jobs:find(tostring(i),1,true)~=nil
    b:highlight(selected)
    b.mark:SetText(review and (selected and "■" or "□") or (selected and "●" or "○"))
    b.mark:SetTextColor(unpack(selected and S.gold or S.muted))
    local assigned=s.assigned==i
    b.available:SetText(assigned and L.CURRENT_ROLE or free[i]>0 and (L.OPEN_SLOTS:format(free[i])) or L.FULL)
    b.available:SetTextColor(unpack(assigned and S.blue or free[i]>0 and S.green or S.muted))
   end
   local line=L.PICK_ROLES
   if s.jobs~="" then
    if review then line=L.PICK_COUNT:format(#s.jobs,G.roleText(s.jobs))
    else
     local role=tonumber(s.jobs)
     line=L.SELECTED..G.roles[role]..((free[role]==0 and s.assigned~=role) and L.WILL_WAIT or "")
    end
   end
   p.status:SetText(line)
  end
  local function change(jobs)
   p.state.jobs=jobs
   p.err:SetText("")
   refresh()
  end
  p.lockAll=U.lockedFeature(p,358,132,106,29,L.ALL_ROLES,"I6")
  p.all=button(p,358,132,106,29,L.ALL_ROLES,function()
   local ok,jobs=G.runPlus("allJobs",p.state.jobs,p.state.group.review)
   if ok and jobs then change(jobs) end
  end)
  for i=1,3 do
   local job=tostring(i)
   local b=button(p,18+(i-1)*151,169,144,60,"",function()
    local s=p.state
    if not s.group.review then return change(job) end
    local picked=s.jobs:find(job,1,true)
    local jobs=picked and s.jobs:gsub(job,"") or s.jobs..job
    -- The leader assigns a role, so the click sequence has no priority.
    local ordered={}
    for n=1,3 do if jobs:find(tostring(n),1,true) then ordered[#ordered+1]=n end end
    change(table.concat(ordered))
   end,"field")
   W.image(b,12,17,26,26,"role"..job):SetVertexColor(unpack(({S.blue,S.green,S.danger})[i]))
   text(b,48,5,68,26,G.roles[i],15)
   b.available=text(b,48,30,85,23,"",13)
   b.mark=text(b,113,4,24,27,"",16,S.gold,"CENTER")
   p.roles[i]=b
  end
  W.bind(p,refresh)
  p.cancel=button(p,18,358,115,32,L.CANCEL_SIGNUP,function()
   local s=p.state
   p:Hide()
   U.cancelSignup(s.group,s.entry)
  end)
  p.submit,p.dismiss=action(p,L.CONFIRM_JOIN,function(s)
   if G.s.groups[s.group.id]~=s.group or s.review~=s.group.review then return done(p,L.RUN_CHANGED) end
   if s.jobs=="" then return done(p,s.review and L.ROLE_REQUIRED or L.PICK_ONE) end
   done(p,G.submit(s.group,s.name,s.jobs,p.signupNote:GetText()))
  end)
 end)
 local e=G.ownEntry(g)
 local default=G.feature("C1") and G.s.default
 local s={group=g,review=g.review,entry=e,name=e and (G.feature("C3") or e.name==G.me) and e.name or (default and G.s.alts[default] and default or G.me),jobs=e and e.jobs or ""}
 if e then
  for _,row in ipairs(G.roster(g)) do if row.actor==e.actor then s.assigned=row.role end end
 end
 local legacy=not g.review and #s.jobs>1
 if legacy then s.jobs="" end
 local height=f.note:display(g.note) and 490 or 404
 f:SetHeight(height)
 W.place(f.err,f,18,height-76,450,27)
 W.place(f.cancel,f,18,height-46,115,32)
 W.place(f.dismiss,f,237,height-46,102,32)
 W.place(f.submit,f,348,height-46,116,32)
 show(f,s)
 f.signupNote:SetText(e and e.signupNote or "")
 f.summary:SetText(G.dungeons[g.d][1].."  ·  "..(g.at==0 and L.IMMEDIATE or G.format(g.at)).."  #"..g.code)
 f.cancel:SetShown(e~=nil)
 if legacy then f.err:SetText(L.SINGLE_NOW) end
end

local function finish(g,rows,stay)
 if rows then G.updateRoster() end
 local why=G.finish(g,rows)
 if why then return G.say(why) end
 if stay then G.say(L.GROUP_CANCELLED..G.dungeons[g.d][1].."  #"..g.code)
 else U.select(5,g.id) end
 if g.owner==G.me and G.feature("G6") and G.s.calendarLinks[g.id] then G.cleanupCalendar(G.s.history[g.id]) end
end
function U.cancelGroup(g,stay)
 if G.locked() or not G.s or not G.active(g) or G.s.groups[g.id]~=g or not G.canManage(g) then
  return G.say(L.ACTIVE_OWNER_ONLY)
 end
 local rev=g.rev
 local when=g.at==0 and L.IMMEDIATE or G.format(g.at)
 local message=G.dungeons[g.d][1].."  #"..g.code.."  ·  "..when
 message=message..L.LEADER_LINE..G.gameName(g.leader)..L.CANCEL_EFFECT
 W.confirm(L.CANCEL_PROMPT,message,L.CONFIRM_CANCEL,function()
  if g.rev~=rev then return G.say(L.CONFIRM_AGAIN) end
  finish(g,nil,stay)
 end,true)
end
function U.depart(g)
 if not G.canDepart(g) or G.live~=g.id or not G.active(g) or G.locked() or G.s.groups[g.id]~=g then return G.say(L.OWNER_START) end
 G.updateRoster()
 local rows=G.departureRows(g)
 if G.capacity(g.d)==10 then
  cover()
  local f=dialog("Departure",L.CHECK_ROSTER,438,function(p)
   p.summary=text(p,20,48,442,30,"",15,S.gold)
   p.entries={}
   for i=1,10 do
    p.entries[i]=text(p,20,80+(i-1)*28,442,27,"",14)
   end
   p.apply=action(p,L.DEPART,function(s)
    p:Hide()
    finish(s.group,s.rows)
   end)
  end)
  show(f,{group=g,rows=rows})
  f.summary:SetText(G.dungeons[g.d][1].."  #"..g.code..L.ACTUAL_GROUP..#rows..L.TEN_PLAYERS)
  for i,label in ipairs(f.entries) do
   local e=rows[i]
   label:SetText(e and ("%02d   %s    %s"):format(i,G.roles[e.role],G.gameName(e.name)) or "")
  end
  f.err:SetText(L.DEPART_EFFECT)
  return
 end
 local names={}
 for _,e in ipairs(rows) do names[#names+1]=G.short(e.name) end
 local message=G.dungeons[g.d][1].." #"..g.code.."  ·  "..#rows..L.ROSTER_LINE..table.concat(names,L.LIST_SEPARATOR)
 message=message..L.DEPART_HISTORY
 W.confirm(L.CHECK_ROSTER,message,L.DEPART,function() finish(g,rows) end)
end
function U.manage(g)
 if not G.canManage(g) or G.s.groups[g.id]~=g or not G.active(g) or G.locked() then return G.say(L.LOGIN_OWNER..G.short(g.owner)) end
 if not G.feature("B12") then return U.basicManage(g) end
 return G.runPlus("team", {G,U,cover,dialog,text,button,done,show,S}, g)
end
function U.refreshApprovalNote()
 local f=panels.Approval
 if not f or not f:IsShown() then return end
 local height=f.signupNote:display(f.state.sign.signupNote or "") and 330 or 252
 if f:GetHeight()==height then return end
 f:SetHeight(height)
 W.place(f.err,f,18,height-76,450,27)
 W.place(f.dismiss,f,237,height-46,102,32)
 W.place(f.apply,f,348,height-46,116,32)
 W.place(f.decline,f,18,height-46,116,32)
end
function U.approve(g,e)
 if not G.active(g) or G.locked() or not G.canManage(g) or G.s.groups[g.id]~=g then return G.say(L.USE_OWNER) end
 local sign=g.signs[e.actor]
 if not sign or sign.jobs~=e.jobs or e.name~=sign.name then return G.say(L.REOPEN_SIGNUP) end
 cover()
 local f=dialog("Approval",L.REVIEW_SIGNUP,252,function(p)
  p.info=text(p,20,50,444,25,"",15,S.blue)
  p.detail=text(p,20,78,444,25,"",13,S.muted)
  p.signupNote=U.noteBlock(p,20,165,442,L.SIGNUP_NOTE,"book")
  text(p,20,119,112,32,L.ASSIGN_ROLE)
  p.choices={}
  for i=1,3 do
   local index=i
   p.choices[i]=button(p,154+(i-1)*104,119,98,32,"",function()
    local role=p.state.options[index]
    if not role then return end
    local _,_,free=G.roster(p.state.g)
    if free[role]<1 then return done(p,L.ROLE_FULL:format(G.roles[role])) end
    p.state.role=role
    p.err:SetText("")
    for j,b in ipairs(p.choices) do b:highlight(index==j) end
   end)
  end
  p.decline=button(p,18,206,116,32,L.DECLINE,function()
   local s=p.state
   p:Hide()
   W.confirm(L.DECLINE,"#"..s.g.code.."  "..G.gameName(s.sign.name).."\n"..L.DECLINE_CONFIRM,L.DECLINE,function()
    U.result(G.accept(s.g,s.e.actor,0,s.sign))
   end,true)
  end,"danger")
  p.apply,p.dismiss=action(p,L.ACCEPT,function(s)
   if not s.role then return done(p,L.PICK_OPEN) end
   done(p,G.accept(s.g,s.e.actor,s.role,s.sign))
  end)
 end)
 local _,_,free=G.roster(g)
 local s={g=g,e=e,sign=sign,options={}}
 for job in sign.jobs:gmatch(".") do
  local r=tonumber(job)
  if r~=e.role then
   s.options[#s.options+1]=r
   if free[r]>0 and not s.role then s.role=r end
  end
 end
 show(f,s)
 U.refreshApprovalNote()
 f.decline:SetShown(e.pending and G.feature("C2") or false)
 f.title:SetText(e.role and L.CHANGE_ROLE or L.REVIEW_SIGNUP)
 f.info:SetText((G.demo and G.short(e.name) or G.gameName(e.name)).."  "..G.levelText(e.name,e.level).."   ·   "..(e.role and L.CURRENTLY..G.roles[e.role] or L.APPLIED_FOR..G.roleText(e.jobs)))
 f.detail:SetText(e.role and (g.review and L.REASSIGN_REVIEW
    or L.REASSIGN_AUTO)
  or e.dc and L.VERIFY_CHAT or L.ASSIGN_REQUESTED)
 f.apply.label:SetText(e.role and L.CONFIRM_ASSIGN or L.ACCEPT)
 for i,b in ipairs(f.choices) do
  local role=s.options[i]
  b:SetShown(role~=nil)
  if role then
   b.label:SetText(G.roles[role]..(free[role]>0 and L.REMAINING..free[role] or L.NO_SPACE))
   b:highlight(role==s.role)
  end
 end
 if not s.role then f.err:SetText(L.ADJUST_SLOTS) end
end
function U.claim(req) G.runPlus("claim",G,clone,req) end
function U.refreshVersions(peers,different)
 if panels.Versions and panels.Versions:IsShown() then G.runPlus("refreshVersions",G,panels.Versions,peers,different) end
end
function U.showVersions()
 if G.demo or not G.s or G.locked() then return end
 if not G.feature("H8") then return U.summary() end
 return G.runPlus("versions", {G,U,cover,dialog,text,button,W,S,show})
end
function U.characters()
 if not G.feature("C1") then return U.profile() end
 return G.runPlus("alts", {G,U,cover,dialog,choice,altList,text,S,action,done,show})
end
-- Both notices share a screen-relative anchor. Reserve space for both even
-- when only one is visible, so that a second notice never moves the first.
local alertWidth,signupHeight,gap,noticeHeight=492,76,2,48
local noticeOffset=signupHeight+gap
local alertHeight=noticeOffset+noticeHeight
local function bounds()
 local w,h=UIParent:GetWidth(),UIParent:GetHeight()
 local scale=math.min(1,(w-16)/alertWidth,(h-16)/alertHeight)
 return scale,math.max(0,w/scale-alertWidth-16),math.max(0,h/scale-alertHeight-16)
end
local function validPosition(pos)
 return type(pos)=="table" and pos.version==1 and type(pos.x)=="number" and
  type(pos.y)=="number" and pos.x>=0 and pos.x<=1 and pos.y>=0 and pos.y<=1
end
local function position(f,pos,offset)
 local scale,w,h=bounds()
 local x,y=0,math.min(12,h+8)
 if validPosition(pos) then x,y=(pos.x-.5)*w,8+pos.y*h end
 f:SetScale(scale)
 f:ClearAllPoints()
 f:SetPoint("TOP",UIParent,"TOP",x,-y-(offset or 0))
 return x,y
end
function U.settings()
 cover()
 local f=dialog("Settings",L.ALERT_SETTINGS,142+31*(#G.prefs+1),function(p)
  local function listen(x,y,label,cue)
   button(p,x,y+1,102,28,label,function()
    p.err:SetText(G.playAlertSound(cue) and "" or L.SOUND_ERROR)
   end)
  end
  for i,t in ipairs(G.prefs) do
   local j=i
   local y=48+31*(j-1)
   W.check(p,20,y,(j==11 or j==12 or j==15) and 220 or 435,t,function() return p.state[j]~=false end,function(v) p.state[j]=v end)
   if j==11 then
    listen(250,y,L.TRY_FORM,"gather")
    listen(362,y,L.TRY_DEPART,"depart")
   elseif j==15 then
    text(p,250,y,102,30,L.CHIME,14,S.muted,"CENTER")
    listen(362,y,L.TRY_CHIME,"placement")
   elseif j==12 then
    text(p,250,y,102,30,L.ALARM,14,S.muted,"CENTER")
    listen(362,y,L.TRY_SIGNUP,"signup")
   end
  end
  local y=48+31*#G.prefs
  text(p,20,y,117,30,L.DURATION,14)
  if G.feature("F11") then
   G.runPlus("durationEditor",G,p,y)
  else
   text(p,138,y,80,30,L.EIGHT_SEC,14,S.blue)
   U.lockedFeature(p,250,y,214,29,L.CUSTOM_DURATION,"F11")
  end
  p.commit=function()
   if G.feature("F10") then G.db.alertPosition=p.pos else p.pos=nil end
   if not G.feature("F11") then p.state.duration=G.db.prefs.duration end
   G.db.prefs=p.state
   if U.signupAlert then position(U.signupAlert,p.pos) end
   if U.alert then position(U.alert,p.pos,noticeOffset) end
   done(p)
  end
  if G.feature("F10") then
   p.adjust=button(p,18,p:GetHeight()-46,164,32,L.MOVE_ALERT,function()
    G.runPlus("adjust",{G,U,W,S,text,button,alertWidth,alertHeight,signupHeight,noticeOffset,noticeHeight,position,bounds},p)
   end,nil,"bell")
  else U.lockedFeature(p,18,p:GetHeight()-46,164,32,L.MOVE_ALERT,"F10") end
  p:HookScript("OnHide",function() if U.alertPreview then U.alertPreview:Hide() end end)
  action(p,L.SAVE_SETTINGS,p.commit)
 end)
 show(f,clone(G.db.prefs))
 f.pos=G.feature("F10") and G.db.alertPosition or nil
end
local function showAlert(f)
 if f.timer then f.timer:Cancel() end
 f:Show()
 local ok,seconds=G.runPlus("seconds",G.db.prefs.duration)
 f.timer=C_Timer.NewTimer(ok and seconds or 8,function() f:Hide() end)
end
function G.signupBanner(heading,detail,withdrawn)
 G.activityBanner(heading,detail,withdrawn and "x" or "join")
end
function G.activityBanner(heading,detail,icon)
 if not U.signupAlert then
  local f=CreateFrame("Frame",nil,UIParent)
  f:SetSize(alertWidth,signupHeight)
  f:SetFrameStrata("DIALOG")
  W.panel(f)
  f.stripe=W.rect(f,0,0,4,76,S.gold)
  f.icon=W.image(f,16,22,32,32,"join")
  f.heading=text(f,60,6,420,26,"",16,S.gold)
  f.detail=text(f,60,32,420,37,"",14)
  f.detail:SetWordWrap(true)
  U.signupAlert=f
 end
 local f=U.signupAlert
 position(f,G.feature("F10") and G.db.alertPosition or nil)
 local color=icon=="x" and S.danger or icon=="flag" and S.green or icon=="book" and S.blue or S.gold
 f.stripe:SetColorTexture(unpack(color))
 f.icon:SetTexture(W.media..icon..".tga")
 f.icon:SetVertexColor(unpack(color))
 f.heading:SetTextColor(unpack(color))
 f.heading:SetText(heading)
 f.detail:SetText(detail)
 showAlert(f)
end
function G.banner(msg)
 if not U.alert then
  local f=CreateFrame("Frame",nil,UIParent)
  f:SetSize(438,noticeHeight)
  f:SetFrameStrata("DIALOG")
  W.panel(f)
  f.label=text(f,10,4,418,40,"",15,S.blue,"CENTER")
  f.label:SetWordWrap(true)
  U.alert=f
 end
 local f=U.alert
 position(f,G.feature("F10") and G.db.alertPosition or nil,noticeOffset)
 f.label:SetText(msg)
 showAlert(f)
end

U.setupBasicPanels(G,U,W,S,icons,cover,dialog,text,button,show)
