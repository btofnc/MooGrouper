local _, G = ...
local L=G.L
-- Identify the Lua actually loaded after /reload. Tests verify the TOC matches.
G.version="0.7.2"
-- Local development builds never advertise a release to other clients.
G.testBuild=false
G.roles = {L.TANK,L.HEALER,L.DPS}
G.prefs = {L.REMIND_30,L.REMIND_10,L.REMIND_5,L.REMIND_TIME,L.REMIND_CHANGES,L.REMIND_PROMOTION,L.REMIND_SIGNUP,L.REMIND_CANCEL,
 L.REMIND_FORM,L.REMIND_DEPART,L.SOUND_STAGE,L.SOUND_SIGNUP}
-- Stable wire indices. Append new entries without renumbering old ones.
-- Forever recommendations only. They never affect eligibility or sync.
G.dungeons = {
 {L.D_SM,"SM",0,token="D_SM",low=30,high=46},
 {L.D_SFK,"SFK",1,token="D_SFK",low=20,high=30},
 {L.D_ZF,"ZF",2,token="D_ZF",low=44,high=54},
 {L.D_BRD,"BRD",3,token="D_BRD",low=52,high=60},
 {L.D_WC,"WC",4,token="D_WC",low=15,high=24},
 {L.D_RFD,"RFD",5,token="D_RFD",low=37,high=46},
 {L.D_BFD,"BFD",6,token="D_BFD",low=24,high=32},
 {L.D_VC,"DM VC",3,token="D_VC",low=17,high=26},
 {L.D_RFC,"RFC",3,token="D_RFC",low=13,high=18},
 {L.D_RFK,"RFK",5,token="D_RFK",low=29,high=38},
 {L.D_GNOMER,"GNOMER",6,token="D_GNOMER",low=29,high=38},
 {L.D_DM,"DM",4,token="D_DM",low=54,high=60},
 {L.D_SCHOLO,"SCHOLO",1,token="D_SCHOLO",low=58,high=60},
 {L.D_STRAT,"STRAT",0,token="D_STRAT",low=58,high=60},
 {L.D_ST,"ST",4,token="D_ST",low=50,high=60},
 {L.D_LBRS,L.ALIAS_LBRS,3,token="D_LBRS",low=55,high=60},
 {L.D_HOT,"HOT",2,token="D_HOT",low=13,high=18},
 {L.D_ROL,L.ALIAS_ROL,1,token="D_ROL",low=15,high=20},
 {L.D_STOCK,L.ALIAS_STOCK,1,token="D_STOCK",low=25,high=29},
 {L.D_WETLANDS,"WETLANDS",2,token="D_WETLANDS",low=24,high=29},
 {L.D_DALARAN,"DALARAN",5,token="D_DALARAN",low=28,high=33},
 {L.D_DROWNED,"DROWNED",6,token="D_DROWNED",low=35,high=40},
 {L.D_KROLDOK,"KROLDOK",3,token="D_KROLDOK",low=40,high=45},
 {L.D_ULDA,"ULDA",2,token="D_ULDA",low=41,high=51},
 {L.D_MARA,"MARA",5,token="D_MARA",low=46,high=55},
 {L.D_ALCAZ,"ALCAZ",6,token="D_ALCAZ",low=48,high=53},
 {L.D_BLACKMAW,"BLACKMAW",3,token="D_BLACKMAW",low=55,high=60},
 {L.D_SHAPER,"SHAPER",2,token="D_SHAPER",low=58,high=60},
 {L.D_SM_GY,"SM GY",0,token="D_SM_GY",low=30,high=38},
 {L.D_SM_LIB,"SM LIB",0,token="D_SM_LIB",low=33,high=41},
 {L.D_SM_ARM,"SM ARM",0,token="D_SM_ARM",low=36,high=44},
 {L.D_SM_CATH,"SM CATH",0,token="D_SM_CATH",low=38,high=46},
 {L.D_DM_E,"DM E",4,token="D_DM_E",low=54,high=60},
 {L.D_DM_W,"DM W",4,token="D_DM_W",low=56,high=60},
 {L.D_DM_N,"DM N",4,token="D_DM_N",low=56,high=60},
 {L.D_STRAT_MAIN,"STRAT MAIN",0,token="D_STRAT_MAIN",low=58,high=60},
 {L.D_STRAT_SIDE,"STRAT SIDE",1,token="D_STRAT_SIDE",low=58,high=60},
 {L.D_UBRS,L.ALIAS_UBRS,3,10,token="D_UBRS",low=58,high=60},
}
function G.capacity(d) return G.dungeons[d] and G.dungeons[d][4] or 5 end
function G.defaultCap(d) return G.capacity(d)==10 and "226" or "113" end
-- Preserve one character per role on the wire, including 10 of one role.
function G.slots(cap,r) return tonumber(cap:sub(r,r),16) end
G.options={}
for i,d in ipairs(G.dungeons) do
 d.range=L.RANGE:format(d.low,d.high)
 d.suggest=L.RECOMMENDED..d.range
 local label=d[1].." · "..d[2]..(d[4] and " · "..L.GROUP_SIZE:format(d[4]) or "").." · "..d.suggest
 d.search=G.dungeonSearch(d.token,d[2])
 G.options[i]={key=i,label=label,search=label:lower().." "..d.search}
end
function G.short(s) return s and s:match("^[^-]+") or "" end
function G.validLevel(v)
 if type(v)=="number" and v>=1 and v<=255 and v==math.floor(v) then return v end
end
function G.levelFor(name,fallback)
 local alt=G.s.alts[name]
 local member=G.members and G.members[name]
 local known=type(alt)=="table" and G.validLevel(alt.level)
 local guild=member and G.validLevel(member.level)
 if known and guild then return math.max(known,guild) end
 return known or guild or G.validLevel(fallback)
end
function G.levelText(name,fallback)
 local level=G.levelFor(name,fallback)
 return level and L.LEVEL:format(level) or L.UNKNOWN_LEVEL
end
-- Validate ASCII delimiters bytewise without classifying UTF-8 bytes by locale.
function G.safe(s) return type(s)=="string" and not s:find("[|~%z\1-\31\127]") end
-- Count UTF-8 characters, not bytes. Reject incomplete or invalid sequences
-- before displaying another client's text in an edit box or tooltip.
G.signupNoteLimit=30
function G.validSignupNote(s)
 if not G.safe(s) or #s>4*G.signupNoteLimit then return false end
 local i,n=1,0
 while i<=#s do
  local a,b=s:byte(i,i+1)
  local bytes=a<128 and 1 or a<194 and 0 or a<224 and 2 or a<240 and 3 or a<=244 and 4 or 0
  if bytes==0 or i+bytes-1>#s then return false end
  for j=i+1,i+bytes-1 do
   local c=s:byte(j)
   if c<128 or c>191 then return false end
  end
  if (a==224 and b<160) or (a==237 and b>=160) or (a==240 and b<144) or (a==244 and b>=144) then return false end
  i,n=i+bytes,n+1
  if n>G.signupNoteLimit then return false end
 end
 return true
end
function G.validName(s)
 return G.safe(s) and #s>0 and #s<=64 and not s:find("[ ,:;!#/@]") and not s:match("^%-")
end
function G.validJobs(s)
 return type(s)=="string" and #s<=3 and s:match("^[123]+$") and not s:match("(.).*%1")
end
function G.check(g)
 if not G.dungeons[g.d] then return L.CHOOSE_DUNGEON end
 if not G.validName(g.owner) or not G.validName(g.leader) then return L.CHOOSE_CHARACTER end
 local size=G.capacity(g.d)
 if type(g.cap)~="string" or not g.cap:match("^[0-9A][0-9A][0-9A]$") or
    G.slots(g.cap,1)+G.slots(g.cap,2)+G.slots(g.cap,3)~=size then return L.SLOT_TOTAL:format(size) end
 if not G.roles[g.role] or g.cap:sub(g.role,g.role)=="0" then return L.LEADER_SLOT end
 if not G.safe(g.note) or #g.note>78 then return L.NOTE_LIMIT end
end
function G.expiry(g) return (g.at>0 and g.at or g.created)+7200+3600*g.extra end
function G.active(g) return g and not g.closed and G.expiry(g)>G.now() end
function G.mine(g) return G.localCharacter(g.owner) end
function G.declined(g,e)
 local a=g.approvals[e.actor]
 return a and a.sign==e.rev and a.declined==true
end
function G.ownEntry(g)
 local own=g.signs[G.me]
 if own and own.jobs~="" and not own.dc and not G.declined(g,own) then return own end
 for actor,e in pairs(g.signs) do
  if G.localCharacter(actor) and e.jobs~="" and not e.dc and not G.declined(g,e) then return e end
 end
end
function G.roleText(jobs)
 local t={}
 for j in jobs:gmatch(".") do t[#t+1]=G.roles[tonumber(j)] end
 return table.concat(t," / ")
end
function G.byCode(code)
 local found
 for _,g in pairs(G.s.groups) do
  if g.code==code and G.active(g) then
   if found then return nil end
   found=g
  end
 end
 return found
end
function G.busy(e,g)
 local state=G.presence[e.actor] or G.presence[e.name]
 if not state or state.untilAt<G.now() then return false end
 if state.id==g.id or (G.live==g.id and G.party[e.name]) then return false end
 return state.id~=""
end
-- Allocation is derived, never written back as a second roster.
function G.roster(g)
 local free, rows, waiting, queue, seen = {},{},{},{},{[g.leader]=true}
 for r=1,3 do free[r]=G.slots(g.cap,r) end
 if g.finished then
  for _,e in ipairs(g.final) do free[e.role]=free[e.role]-1 end
  return g.final,waiting,free
 end
 free[g.role]=free[g.role]-1
 rows[1]={name=g.leader,actor=g.owner,role=g.role,lead=true,level=g.leaderLevel}
 for _,e in pairs(g.signs) do
  if e.jobs~="" and not G.declined(g,e) then queue[#queue+1]=e end
 end
 table.sort(queue,function(a,b)
  if a.first~=b.first then return a.first<b.first end
  return a.actor<b.actor
 end)
 for _,e in ipairs(queue) do
  local a=g.approvals[e.actor]
  local approved=a and a.sign==e.rev and a.role or nil
  local pending=(g.review or e.dc) and not approved
  local row={actor=e.actor,name=e.name,jobs=e.jobs,dc=e.dc,pending=pending,level=e.level,signupNote=e.signupNote}
  if not pending and not seen[e.name] and not (g.live and G.busy(e,g)) then
   local order=approved and tostring(approved) or e.jobs
   for j in order:gmatch(".") do
    local r=tonumber(j)
    if free[r]>0 and e.jobs:find(j,1,true) then
     free[r]=free[r]-1
     row.role=r
     rows[#rows+1]=row
     seen[e.name]=true
     break
    end
   end
  end
  if not row.role then waiting[#waiting+1]=row end
 end
 table.sort(rows,function(a,b)
  if a.role~=b.role then return a.role<b.role end
  if a.lead~=b.lead then return a.lead==true end
  return a.actor<b.actor
 end)
 return rows,waiting,free
end
-- SavedVariables v1 uses these exact values. Only translate them at display time.
G.historyCodes={DEPARTED="已出發",CANCELLED="已取消",EXPIRED="已過期"}
local historyLabels={}
for key,code in pairs(G.historyCodes) do historyLabels[code]=L[key] end
function G.historyLabel(code) return historyLabels[code] or code end
G.historyLifetime=30*86400
local retention=G.historyLifetime
local function validHistory(h,id,now)
 if type(h)~="table" or h.id~=id or type(h.finished)~="number" or h.finished<=now-retention
    or h.finished>now+300 or type(h.at)~="number" or type(h.cap)~="string" or not G.safe(h.code)
    or not G.safe(h.note) or G.check(h) or type(h.final)~="table" or #h.final<1 or #h.final>G.capacity(h.d)
    or (h.status~=G.historyCodes.DEPARTED and h.status~=G.historyCodes.CANCELLED and h.status~=G.historyCodes.EXPIRED) then return false end
 local personal,lead=G.s.alts[h.owner]~=nil,false
 local seen,slots={},{}
 for i=1,3 do slots[i]=G.slots(h.cap,i) end
 for _,e in ipairs(h.final) do
  if type(e)~="table" or not G.validName(e.name) or seen[e.name] or not G.roles[e.role] or slots[e.role]<1 then return false end
  seen[e.name]=true
  slots[e.role]=slots[e.role]-1
  if e.name==h.leader and e.role==h.role then lead=true end
  if h.status==G.historyCodes.DEPARTED and G.s.alts[e.name] then personal=true end
 end
 return personal and lead
end

-- Only the leader's confirmed party is a record of attendance. Never infer
-- past participation from the current signup queue or online presence.
function G.archive(g)
 if G.s.clearedHistory[g.id] then return end
 local now=G.now()
 local h={id=g.id,d=g.d,owner=g.owner,leader=g.leader,role=g.role,code=g.code,
  note=g.note,at=g.at,cap=g.cap,review=g.review,closed=true,final={}}
 if g.departCount then
  if type(g.departCount)~="number" or g.departCount<1 or g.departCount>G.capacity(g.d) or type(g.final)~="table" then return end
  h.status,h.finished=G.historyCodes.DEPARTED,g.finishedAt or g.rev
  for i=1,g.departCount do
   local e=g.final and g.final[i]
   if type(e)~="table" then return end
   h.final[i]={name=e.name,role=e.role,lead=e.name==g.leader}
  end
 elseif G.s.alts[g.owner] and (g.closed or G.expiry(g)<=now) then
  h.status=g.closed and G.historyCodes.CANCELLED or G.historyCodes.EXPIRED
  h.finished=g.closed and (g.finishedAt or g.rev) or G.expiry(g)
  for _,e in ipairs(G.roster(g)) do h.final[#h.final+1]={name=e.name,role=e.role,lead=e.lead} end
 else return end
 if validHistory(h,h.id,now) then G.s.history[h.id]=h end
end
-- Keep closed groups for sync. A local marker prevents cleanup or a replay
-- of the final party from recreating a record during its retention period.
function G.clearHistory(state,records)
 if G.locked() or not state or state~=G.s then return end
 local count=0
 for _,h in ipairs(records) do
  if state.history[h.id]==h and G.visibleHistory(h) then
   state.clearedHistory[h.id]=h.finished+retention
   state.history[h.id]=nil
   count=count+1
  end
 end
 return count
end
function G.departureRows(g)
 local rows={{name=g.leader,role=g.role}}
 for _,e in ipairs(G.roster(g)) do
  if not e.lead and G.party[e.name] then rows[#rows+1]={name=e.name,role=e.role} end
 end
 return rows
end
function G.list(tab,query,when,role)
 local found={}
 if tab==5 then
  local ok,match=G.runPlus("history",G,query,when)
  for id,h in pairs(G.s.history) do
   if validHistory(h,id,G.now()) and G.visibleHistory(h) and (not ok or match(h)) then found[#found+1]=h end
  end
  table.sort(found,function(a,b) if a.finished~=b.finished then return a.finished>b.finished end return a.id<b.id end)
  return found
 end
 for _,g in pairs(G.s.groups) do
  local d=G.dungeons[g.d]
  if G.active(g) and d and (tab==1 or tab==2 and G.ownEntry(g) or tab==3 and G.mine(g))
    and (when==1 or when==2 and g.at==0 or when==3 and g.at>0)
    and (d.search.." "..g.code:lower()):find(query:lower(),1,true) then
   local _,_,free=G.roster(g)
   if role==1 or free[role-1]>0 then found[#found+1]=g end
  end
 end
 table.sort(found,function(a,b) if a.at~=b.at then return a.at<b.at end return a.id<b.id end)
 return found
end

function G.newState()
 return {groups={},alts={},alerts={},inbox={},serial=0,calendarTests={},history={},clearedHistory={},calendarLinks={}}
end
function G.clean()
 local now=G.now()
 for id,untilAt in pairs(G.s.clearedHistory) do
  if type(untilAt)~="number" or untilAt<=now then G.s.clearedHistory[id]=nil end
 end
 for id,h in pairs(G.s.history) do
  if not validHistory(h,id,now) then G.s.history[id]=nil end
 end
 for k,g in pairs(G.s.groups) do
  local invalid=type(g)~="table" or type(g.created)~="number" or type(g.at)~="number" or type(g.extra)~="number"
    or type(g.signs)~="table" or type(g.approvals)~="table" or type(g.cap)~="string"
    or g.id~=k or not g.code or type(g.rev)~="number" or G.check(g)
  if not invalid then
   for _,key in ipairs({"tickets","grants","managers"}) do
    if type(g[key])~="table" then g[key]=nil end
   end
   for _,e in pairs(g.signs) do
    if type(e)=="table" and (e.noteRev~=nil or e.signupNote~=nil) then
     if type(e.noteRev)~="number" or e.noteRev<1 or e.noteRev>now+300 or e.noteRev~=math.floor(e.noteRev)
       or e.jobs=="" or e.dc or (e.signupNote~=nil and not G.validSignupNote(e.signupNote)) then
      e.noteRev,e.signupNote=nil,nil
     end
    end
   end
   if not G.s.history[k] and not G.active(g) then G.archive(g) end
  end
  if invalid or G.expiry(g)<now-86400 or (g.closed and g.rev<=now-retention) then
   G.s.groups[k]=nil
   G.s.alerts[k]=nil
  end
 end
 for id in pairs(G.s.calendarLinks) do
  if not G.s.groups[id] and not G.s.history[id] then G.s.calendarLinks[id]=nil end
 end
 for k,r in pairs(G.s.inbox) do
  if type(r)~="table" or not r.expires or r.expires<now then G.s.inbox[k]=nil end
 end
end
function G.refresh()
 G.checkAssignments()
 if G.draw and G.window and G.window:IsShown() and not G.locked() then G.draw() end
end
function G.notice(pref,msg)
 if G.db.prefs[pref]~=false then
  G.say(msg)
  if G.banner and not G.locked() then G.banner(msg) end
 end
end
-- Resolve new entries after presence packets arrive. For a withdrawal we
-- need the old assignment before the next applicant takes that slot.
local function signupStatus(g,e)
 local rows,waiting=G.roster(g)
 for _,r in ipairs(rows) do if r.actor==e.actor then return L.CONFIRMED..G.roles[r.role] end end
 for _,r in ipairs(waiting) do if r.actor==e.actor and r.pending then return L.PENDING end end
 return L.WAITLIST
end
-- Only transitions from a known signup can arm a notice. A closed group
-- arrives before its final party, which may be replayed during later syncs.
local stages={}
local function stageMessage(g,e,item)
 local name=G.short(e.name)
 if not item.depart then
  local status=G.busy(e,g) and L.IN_OTHER_GROUP or signupStatus(g,e)
  return L.FORM,L.FORMED:format(G.short(g.leader),name,status),"bell","gather"
 end
 local missing=false
 for i=2,g.departCount do
  local row=g.final[i]
  if not row then missing=true
  elseif row.name==e.name then
   return L.DEPART,L.HEAD_TO:format(name,G.dungeons[g.d][1]),"flag","depart"
  end
 end
 if not missing then return L.CLOSED,L.NOT_ON_ROSTER:format(name),"book" end
 if item.timeout then return L.CLOSED,L.ROSTER_PENDING,"book" end
end
function G.flushStages()
 if G.locked() or G.demo then return end
 for id,item in pairs(stages) do
  local g=G.s==item.state and G.s.groups[id]
  local e=g and G.ownEntry(g)
  if not e or e.first~=item.first or G.db.prefs[item.depart and 10 or 9]==false
    or (not item.depart and (not G.active(g) or not g.live)) then
   stages[id]=nil
  else
   local title,detail,icon,sound=stageMessage(g,e,item)
   if title then
    stages[id]=nil
    local heading=title.."  ·  "..G.dungeons[g.d][1].."  #"..g.code
    G.say("|cffffca64"..heading.."|r  "..detail)
    G.activityBanner(heading,detail,icon)
    if sound and G.db.prefs[11]~=false then G.playAlertSound(sound) end
   end
  end
 end
end
function G.queueStage(g,e)
 -- Ignore stale snapshots received after logging back in.
 if G.mine(g) or g.rev<G.now()-150 then return end
 local item={state=G.s,first=e.first,depart=g.departCount}
 stages[g.id]=item
 G.flushStages()
 if item.depart and stages[g.id]==item then
  C_Timer.After(10,function()
   if stages[g.id]==item then item.timeout=true;G.flushStages() end
  end)
 end
end
local incoming
function G.flushSignups()
 local batch=incoming
 if not batch or G.locked() or G.demo then return end
 incoming=nil
 if G.s~=batch.state then return end
 local heading,detail,joined,cancelled=nil,nil,0,0
 for _,item in ipairs(batch) do
  local g=G.s.groups[item.id]
  local current=g and g.signs[item.actor]
  local removed=item.removed
  local valid=current and ((removed and current.jobs=="") or
    (not removed and current.jobs~="" and current.first==item.first))
  if valid and G.db.prefs[removed and 8 or 7]~=false and G.active(g) and G.mine(g) then
   local e=removed or current
   local status=item.status or signupStatus(g,e)
   if not removed and G.busy(e,g) then status=L.IN_OTHER_GROUP end
   if removed then cancelled=cancelled+1 else joined=joined+1 end
   heading=(removed and L.WITHDRAW_ALERT or L.NEW_SIGNUP).."  ·  "..G.dungeons[g.d][1].."  #"..g.code
   detail=G.gameName(e.name).."  "..G.levelText(e.name,e.level).."  ·  "..G.roleText(e.jobs).."  ·  "..status
   G.say((removed and "|cffff897d" or "|cffffca64")..heading.."|r  "..detail)
  end
 end
 if joined+cancelled>1 then
  if cancelled==0 then heading=L.NEW_COUNT:format(joined)
  elseif joined==0 then heading=L.CANCEL_COUNT:format(cancelled)
  else heading=L.JOINED_COUNT:format(joined,cancelled) end
  detail=L.SEE_CHANGES
 end
 if heading then
  G.signupBanner(heading,detail,cancelled>0)
  if joined>0 and G.db.prefs[12]~=false then G.playAlertSound("signup") end
 end
end
function G.queueSignup(g,e,withdrawn)
 if G.demo or not G.mine(g) or e.jobs=="" or G.db.prefs[withdrawn and 8 or 7]==false then return end
 if not incoming or incoming.state~=G.s then
  local batch={state=G.s,seen={}}
  incoming=batch
  C_Timer.After(.7,function() if incoming==batch then G.flushSignups() end end)
 end
 -- Coalesce rapid changes for a single character to the final state.
 local key=g.id.."~"..e.actor
 local item=incoming.seen[key]
 if not item then
  item={id=g.id,actor=e.actor}
  incoming.seen[key]=item
  incoming[#incoming+1]=item
 end
 item.first=e.first
 item.removed=withdrawn and e or nil
 item.status=withdrawn and (L.WAS..signupStatus(g,e)) or nil
end
function G.remind()
 G.checkAssignments()
 for id,g in pairs(G.s.groups) do
  local own=G.ownEntry(g)
  if G.active(g) and (G.mine(g) or own) then
   local a=G.s.alerts[id] or {}
   G.s.alerts[id]=a
   local name=G.dungeons[g.d][1].." · "..G.short(own and own.name or g.leader)
   if g.at>0 then
    local delta=g.at-G.now()
    for i,sec in ipairs({1800,600,300,0}) do
     if delta<=sec and delta>sec-35 and a[i]~=g.at then
      a[i]=g.at
      G.notice(i,name.." · "..G.prefs[i])
     end
    end
   end
  end
 end
end

function G.allowedJobs(g,jobs) return G.validJobs(jobs) and (g.review or #jobs==1) end
