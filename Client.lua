local ADDON,G=...
local L=G.L
local function readable(v) return not issecretvalue or not issecretvalue(v) end
function G.locked() return InCombatLockdown and InCombatLockdown() end
-- Forever built-in sound kits. Only play locally chosen cues, never packet data.
local alertSounds={
 placement=316493, -- A: Bell Ring for acceptance, reassignment and promotion
 signup=12889, -- Forever AlarmClockWarning3
 gather=8463, -- Forever PVPThroughQueue (FileDataID 568011), invitation to enter a battleground
 depart=8960, -- Forever ReadyCheck
}
function G.playAlertSound(cue)
 local kit=alertSounds[cue]
 if not kit or not PlaySound then return false end
 local ok,played=pcall(PlaySound,kit,"Master")
 return ok and played~=false
end
function G.now() return GetServerTime and GetServerTime() or time() end
function G.say(t) print("|cff73baff[MooGrouper]|r "..t) end
local offset=0
local function clock()
 local c=C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
 if c and c.year and c.month and c.monthDay and c.hour and c.minute then
  local now=G.now()
  offset=time({year=c.year,month=c.month,day=c.monthDay,hour=c.hour,min=c.minute,sec=now%60})-now
  G.serverClock=true
 end
end
function G.format(t,fmt) return date(fmt or "%m/%d %H:%M",t+offset) end
function G.timeParts(t)
 return date("*t",t+offset)
end
function G.monthDays(year,month)
 if month==2 then
  return year%4==0 and (year%100~=0 or year%400==0) and 29 or 28
 end
 return (month==4 or month==6 or month==9 or month==11) and 30 or 31
end
-- Round trip the displayed fields so time() cannot normalize an invalid
-- date (or a missing local hour) into a different booking.
function G.timeAt(y,m,d,h,i)
 if not y or not m or not d or not h or not i or y<1970 or y>2099 or m<1 or m>12
  or d<1 or d>G.monthDays(y,m) or h<0 or h>23 or i<0 or i>59 then return end
 local ok,value=pcall(time,{year=y,month=m,day=d,hour=h,min=i,sec=0})
 if not ok or type(value)~="number" then return end
 local t=value-offset
 local p=G.timeParts(t)
 if p.year==y and p.month==m and p.day==d and p.hour==h and p.min==i then return t end
end
function G.parseDate(str)
 local year,rest=str:match("^(%d%d%d%d)/(.+)$")
 if year then str=rest end
 local m,d,h,i=str:match("^(%d%d?)/(%d%d?)%s+(%d%d?):(%d%d)$")
 if not i then return end
 local t=G.timeAt(tonumber(year) or G.timeParts(G.now()).year,tonumber(m),tonumber(d),tonumber(h),tonumber(i))
 if t and t>G.now() then return t end
end
-- Forever returns the two parts of a character name separately for units
-- and space-separated for chat. Keep the existing saved/wire key intact.
local function splitName(name)
 name=name:match("^[ \t]*(.-)[ \t]*$")
 name=name:gsub("[ \t]*%-[ \t]*","-",1)
 local first,last=name:match("^([^ \t%-]+)[ \t]+([^ \t%-]+)$")
 if not first then first,last=name:match("^([^ \t%-]+)[ \t]+([^ \t%-]+)%-[^ \t%-]+$") end
 if not first then first,last=name:match("^([^ \t%-]+)%-(.*)$") end
 return first or name,last
end
function G.full(name,second)
 if type(name)~="string" or name=="" then return end
 local first,last=splitName(name)
 if last and last~="" then second=last end
 if not second or second=="" then second=G.realm end
 if not second or first=="" then return end
 return first.."-"..second:gsub("[ \t]+","")
end
function G.gameName(id)
 return (id:gsub("%-"," ",1))
end
local function lookupFirst(first,online)
 local found
 for id,entry in pairs(G.members or {}) do
  if (not online or entry.online) and G.short(id):lower()==first:lower() then
   if found then return nil,L.AMBIGUOUS_NAME end
   found=id
  end
 end
 return found
end
-- Calendar fields and typed names must be plain text, never chat links.
function G.inputName(value)
 if not readable(value) or type(value)~="string" then return end
 local first,last=value:match("^([^ %-]+) +([^ %-]+)$")
 if not first and not G.validName(value) then return end
 if not first and not value:find("-",1,true) then
  local match,why=lookupFirst(value)
  if why then return end
  if match then return match end
 end
 local id=first and G.full(first,last) or G.full(value)
 if G.validName(id) then return id end
end
-- Resolve only the event's sender field. A player link's visible label and
-- the owner in a relayed packet are not proof of the sender's identity.
function G.senderName(raw,roster)
 if type(raw)~="string" then return nil,L.SENDER_TYPE..type(raw) end
 if #raw>512 then return nil,L.SENDER_LONG end
 local name=raw:match("^[ \t]*(.-)[ \t]*$")
 if name=="" then return nil,L.SENDER_EMPTY end
 name=name:match("^|c%x%x%x%x%x%x%x%x(.-)|r$") or name
 name=name:match("^|Hplayer:([^:|]+):[^|]*|h.-|h$") or name:match("^|Hplayer:([^:|]+)|h.-|h$") or name
 name=name:match("^%[([^%[%]]+)%]$") or name
 if name:find("|",1,true) then return nil,L.SENDER_TAG end
 local first,last=splitName(name)
 if not roster and not last and G.validName(first) then
  local found,why=lookupFirst(first)
  if found or why then return found,why end
 end
 local id=G.full(name)
 if G.validName(id) and not id:find("[%[%]]") then return id end
 if id and #id>64 then return nil,L.SENDER_BYTES end
 local byte=name:match("[ ,:;!#/@~%[%]%z\1-\31\127]")
 return nil,byte and (L.SENDER_CHAR):format(byte:byte()) or L.SENDER_INVALID
end
local function unit(id)
 local n,r=UnitFullName(id)
 if readable(n) and readable(r) then return G.full(n,r) end
end

local function rememberLevel(name,value)
 local alt=G.s.alts[name]
 if type(alt)~="table" or not readable(value) then return end
 local level=G.validLevel(value)
 if level then alt.level=math.max(G.validLevel(alt.level) or 0,level) end
end
function G.updateRoster()
 if G.demo or not G.s or G.locked() then return end
 if UnitLevel then rememberLevel(G.me,UnitLevel("player")) end
 local names,complete=G.beginPlusRoster(),false
 local guild={}
 if GetNumGuildMembers and GetGuildRosterInfo then
  local count=GetNumGuildMembers()
  if readable(count) and type(count)=="number" then
   complete=count>0
   for i=1,(count or 0) do
    local n,_,_,level,class,_,_,_,online,file=GetGuildRosterInfo(i)
    if not readable(n) or type(n)~="string" or n=="" then complete=false
    elseif names then names[#names+1]=n end
    if readable(n) and n and readable(online) and readable(class) and readable(file) then
     local id=G.senderName(n,true)
     if id then
      local lv=readable(level) and G.validLevel(level) or nil
      guild[id]={online=online,class=class,file=file,level=lv}
      rememberLevel(id,lv)
     end
    end
   end
  end
 end
 G.endPlusRoster(names,complete)
 G.members=guild
 if G.UI.refreshCharacters then G.UI.refreshCharacters() end
 G.syncRoster()
 G.restoreManagement()
 local group=IsInGroup()
 if not readable(group) then return end
 G.grouped=group
 G.raid=false
 G.party={[G.me]=true}
 if group then
  local raid=IsInRaid()
  if readable(raid) then
   G.raid=raid
   for i=1,(raid and 40 or 4) do
    local n=unit((raid and "raid" or "party")..i)
    if n then G.party[n]=true end
   end
  end
 end
 G.report()
 G.refresh()
end

local function named(v)
 return readable(v) and type(v)=="string" and v~=""
end
local function clubName()
 if not C_Club or not C_Club.GetGuildClubId or not C_Club.GetClubInfo then return end
 local ok,id=pcall(C_Club.GetGuildClubId)
 if not ok or not readable(id) or not id then return end
 local success,info=pcall(C_Club.GetClubInfo,id)
 if success and readable(info) and info and named(info.name) then return info.name end
end
local function identity()
 local guild,_,_,gr=GetGuildInfo("player")
 local member
 if IsInGuild then member=IsInGuild() end
 if not readable(member) or not readable(guild) then return L.GUILD_UNAVAILABLE end
 if member==false then return L.NO_GUILD end
 if not named(guild) then guild=clubName() end
 if not named(guild) then return member and L.GUILD_PENDING or L.WAIT_GUILD end
 local name,second=UnitFullName("player")
 if not readable(name) or not readable(second) then return L.PLAYER_UNAVAILABLE end
 if (not named(name) or not named(second)) and UnitName then
  local n,s=UnitName("player")
  if named(n) and (not named(name) or named(s)) then name,second=n,named(s) and s or second end
 end
 if not named(name) then return L.WAIT_PLAYER end
 local _,suffix=splitName(name)
 if named(suffix) then second=suffix end
 local realm=GetNormalizedRealmName()
 if not named(realm) and GetRealmName then
  local raw=GetRealmName()
  if named(raw) then realm=raw:gsub("[ \t]+","") end
 end
 -- A surname is not a guild partition. Characters with distinct surnames
 -- share one guild bucket even before the club ID becomes available.
 local guildRealm=(named(gr) and gr or named(realm) and realm or "Forever"):gsub("[ \t]+","")
 if not named(realm) then realm=second end
 if not named(realm) then return L.WAIT_REALM end
 realm=realm:gsub("[ \t]+","")
 local me=G.full(name,named(second) and second or realm)
 if not G.validName(me) then return L.WAIT_FULL_NAME end
 local clubID
 if C_Club and C_Club.GetGuildClubId then
  local ok,id=pcall(C_Club.GetGuildClubId)
  if ok and readable(id) and (type(id)=="number" or type(id)=="string") and id~="" and tostring(id)~="0" then
   clubID=tostring(id)
  end
 end
 local key=guildRealm.."/"..guild
 local existing=G.db.guilds[key]
 if clubID and type(existing)=="table" and existing.clubID and existing.clubID~=clubID then
  key=guildRealm.."#"..clubID.."/"..guild
 end
 -- Guild realm data can arrive later than the player identity. Reuse the
 -- saved account bucket only for a matching realm or a verified guild ID.
 for old,s in pairs(G.db.guilds) do
  if type(old)=="string" and type(s)=="table" then
   local r,n=old:match("^([^/]+)/(.+)$")
   if n==guild and clubID and s.clubID==clubID then key=old;break end
   if n==guild and not G.db.guilds[key] and r==second and type(s.alts)=="table" and s.alts[me]
     and (not clubID or not s.clubID or s.clubID==clubID) then key=old end
   if n==guild and r:gsub("[ \t]+","")==guildRealm and not G.db.guilds[key]
     and (not clubID or not s.clubID or s.clubID==clubID) then key=old end
  end
 end
 return nil,key,me,guild,realm,clubID
end

local nextRoster=0
local function requestRoster()
 if G.now()<nextRoster or not C_GuildInfo or not C_GuildInfo.GuildRoster then return end
 nextRoster=G.now()+10
 pcall(C_GuildInfo.GuildRoster)
end
local function identify()
 if G.demo or not G.db or G.locked() then return end
 local reason,key,me,guild,realm,clubID=identity()
 G.identityReason=reason
 if G.s and not reason and G.key==key and G.me==me then
  if clubID then G.s.clubID=clubID end
  return
 end
 if G.s and G.window then
  G.MooWidgets.hideMenu()
  G.MooWidgets.dismissConfirm()
  G.closeDialogs()
  G.UI.id=nil
 end
 G.invalidatePlus()
 if reason then
  G.s,G.key,G.me,G.guild,G.live=nil,nil,nil,nil,nil
  G.ready=false
  G.refresh()
  return
 end
 G.realm=realm
 G.key,G.me,G.guild=key,me,guild
 local s=G.db.guilds[key]
 if type(s)~="table" then s=G.newState() end
 for k,v in pairs(G.newState()) do if type(s[k])~=type(v) then s[k]=v end end
 G.db.guilds[key]=s
 if clubID then s.clubID=clubID end
 G.s=s
 local class,file=UnitClass("player")
 if readable(class) and readable(file) then
  local old=s.alts[me]
  s.alts[me]={class=class,file=file,level=type(old)=="table" and G.validLevel(old.level) or nil}
 end
 G.party,G.members,G.invites,G.presence,G.live={},{},{},{},nil
 clock()
 G.clean()
 G.startSync()
 G.updateRoster()
 G.refresh()
 requestRoster()
end

-- A roster request can itself produce GUILD_ROSTER_UPDATE. Only explicit
-- attempts start a bounded retry chain, never a roster callback.
local retryPending=false
local function retry(step)
 if G.s or G.demo or not G.db or G.locked() or retryPending or step>4 then return end
 retryPending=true
 C_Timer.After(2^(step-1),function()
  retryPending=false
  if G.s or G.demo or G.locked() then return end
  identify()
  if not G.s then
   if step==4 then requestRoster() end
   retry(step+1)
  end
 end)
end
function G.checkGuild()
 if G.demo or G.locked() or not G.db then return end
 identify()
 if not G.s then requestRoster();retry(1) end
end
function G.announcementRemaining(g)
 local ok,left=G.runPlus("remaining",G,g)
 return ok and left or 0
end
-- Only initial creation opens a draft. The separate repost action is an
-- explicit player click and must never be queued, retried or sent by timer.
local function prepareAnnouncement(body)
 local util=ChatFrameUtil
 local active=util and util.GetActiveWindow or ChatEdit_GetActiveWindow
 local open=util and util.OpenChat or ChatFrame_OpenChat
 if active then
  local ok,box=pcall(active)
  if not ok or not readable(box) or box then
   return L.CHAT_BUSY
  end
 end
 local draft=(SLASH_GUILD1 or "/g").." "..body
 if open then
  local ok,result=pcall(open,draft)
  if ok and readable(result) and result~=false then
   G.say(L.CHAT_DRAFT)
   return
  end
 end
 G.UI.copyAnnouncement(draft)
end
local function posted(msg,sender)
 local code=msg:match("^%[MooGrouper #([A-Z0-9]+)%] ")
 if not code or not readable(sender) then return end
 local id=G.senderName(sender)
 if id==G.me then G.runPlus("posted",code) end
 if id then G.announcementSeen(code,id) end
end
function G.announce(g,direct)
 if direct and not G.feature("E2") then return L.PLUS_ONLY end
 if G.demo then return L.DEMO_NO_POST end
 if G.locked() or not G.s or not G.active(g) or not G.canManage(g) or G.s.groups[g.id]~=g then return L.CANNOT_POST end
 local remaining=G.announcementRemaining(g)
 if remaining>0 then return L.POST_COOLDOWN..remaining..L.SECONDS end
 local restricted=C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
 if restricted then
  local ok,value=pcall(restricted)
  if not ok or not readable(value) or value then return L.CHAT_LIMIT end
 end
 local rows,_,free=G.roster(g)
 local need={}
 for i,n in ipairs(free) do if n>0 then need[#need+1]=L.GROUP_NEEDS:format(G.roles[i],n) end end
 local body=("[MooGrouper #%s] %s %s %s %d/%d %s"):format(
  g.code,G.dungeons[g.d][1],g.at==0 and L.IMMEDIATE or G.format(g.at),
  g.review and L.REVIEW or L.FIRST,#rows,G.capacity(g.d),#need>0 and L.NEED..table.concat(need," ") or L.FULL_WAIT)
 local ok,suffix=G.runPlus("signupHint",g.code)
 if ok then body=body..suffix end
 if direct then
  local sent,err=G.runPlus("repost",G,g,body,readable)
  if not sent then return L.PLUS_ONLY end
  return err
 end
 return prepareAnnouncement(body)
end
function G.gather(g)
 if G.locked() or not G.active(g) or not G.canManage(g) or G.s.groups[g.id]~=g then return L.CANNOT_GATHER end
 if G.live and G.live~=g.id then
  local old=G.s.groups[G.live]
  if G.active(old) then
   old.live=false
   local why=G.save(old)
   if why then old.live=true;return why end
  end
  G.live=nil
 end
 local wasLive=g.live
 g.live=true
 local err=G.save(g)
 if err then g.live=wasLive;return err end
 G.live=g.id
 G.report()
 G.refresh()
end
function G.convertRaid(g)
 if G.demo or G.locked() or not G.s or not G.active(g) or G.s.groups[g.id]~=g or not G.canManage(g)
    or G.live~=g.id or G.capacity(g.d)~=10 then return L.RAID_OWNER_ONLY end
 G.updateRoster()
 if not G.canManage(g) or G.live~=g.id then return L.RAID_OWNER_ONLY end
 if not G.grouped or G.raid then return L.PARTY_FIRST end
 if not C_PartyInfo or not C_PartyInfo.ConvertToRaid then return L.USE_RAID_MENU end
 local ok,result=pcall(C_PartyInfo.ConvertToRaid)
 if not ok or result==false then return L.CONVERSION_FAILED end
end
function G.invite(g,e)
 if not G.active(g) or not G.canManage(g) or G.s.groups[g.id]~=g or G.locked() or G.party[e.name] then return L.CANNOT_INVITE end
 if G.busy(e,g) then return L.IN_OTHER_GROUP end
 if G.live~=g.id then return L.START_FIRST end
 if G.capacity(g.d)==10 then
  local count=0
  for _ in pairs(G.party) do count=count+1 end
  if count>=10 then return L.RAID_FULL end
  if not G.raid and count>=5 then return L.CONVERT_FIRST end
 end
 if G.invites[e.name] and G.invites[e.name]>G.now() then return L.INVITED end
 if not G.demo then
  if not C_PartyInfo or not C_PartyInfo.InviteUnit then return L.INVITE_FAILED end
  local ok,result=pcall(C_PartyInfo.InviteUnit,G.gameName(e.name))
  if not ok or not readable(result) or result==false then return L.INVITE_FAILED end
 end
 G.invites[e.name]=G.now()+30
 G.refresh()
end

local function init()
 local db=MooGrouperDB
 if db~=nil and (type(db)~="table" or db.version~=1 or type(db.guilds)~="table") then
  G.say(L.SAVE_INCOMPATIBLE)
  return
 end
 db=db or {version=1,guilds={}}
 if type(db.prefs)~="table" then db.prefs={} end
 MooGrouperDB=db
 G.db=db
end
local function tick()
 if G.demo or G.locked() then return end
 if not G.s then
  if G.window and G.window:IsShown() then identify() end
  return
 end
 if G.live and not G.active(G.s.groups[G.live]) then G.live=nil end
 G.remind()
 G.refresh()
end
local function event(_,ev,...)
 if not G.demo and (ev=="PLAYER_GUILD_UPDATE" or ev=="GUILD_ROSTER_UPDATE" or ev=="PLAYER_ENTERING_WORLD") then
  G.invalidatePlus()
 end
 if G.demo then return end
 if ev=="ADDON_ACTION_BLOCKED" or ev=="ADDON_ACTION_FORBIDDEN" then
  if readable(...) and (...==ADDON or ...=="MooGrouper_Plus") then G.runPlus("blocked") end
  return
 end
 if ev=="ADDON_LOADED" then if ...==ADDON then init() end return end
 if not G.db then return end
 if ev=="PLAYER_LOGIN" or ev=="PLAYER_ENTERING_WORLD" or ev=="PLAYER_REGEN_ENABLED" then
  G.setupMinimap()
 end
 if ev=="PLAYER_LOGIN" then
  G.checkGuild()
  C_Timer.NewTicker(2,G.discover)
  C_Timer.NewTicker(15,tick)
  C_Timer.NewTicker(60,function()
   if G.s and not G.locked() and not G.demo then
    G.clean()
    if G.ready then G.guildHeartbeat();G.shareOwn(false) else G.request() end
    G.report()
   end
  end)
  return
 end
 if ev=="PLAYER_ENTERING_WORLD" or ev=="PLAYER_GUILD_UPDATE" or ev=="PLAYER_REGEN_ENABLED" then
  G.checkGuild()
  if G.s then G.updateRoster() end
  if G.s and ev=="PLAYER_REGEN_ENABLED" then G.checkAssignments();G.flushSignups();G.flushStages() end
  if G.s and (ev=="PLAYER_REGEN_ENABLED" or not G.ready) then G.request() end
  return
 end
 if ev=="INITIAL_CLUBS_LOADED" or (not G.s and (ev=="GUILD_ROSTER_UPDATE" or ev=="CLUB_ADDED" or ev=="CLUB_UPDATED")) then
  identify()
  return
 end
 if not G.s then return end
 if ev=="PLAYER_LEVEL_UP" then
  rememberLevel(G.me,...)
  if not G.locked() then
   G.UI.refreshCharacters()
   G.report()
   G.refresh()
  end
  return
 elseif ev=="CHAT_MSG_ADDON" then
  local tag,body,ch,sender=...
  if readable(tag) and readable(body) and readable(ch) and body then
   if readable(sender) then G.receive(tag,body,ch,sender)
   else G.receive(tag,body,ch,nil,L.SENDER_RESTRICTED) end
  end
  return
 elseif ev=="CHAT_MSG_GUILD" then
  local msg,sender=...
  if readable(msg) and type(msg)=="string" then posted(msg,sender) end
 end
 if G.locked() then return end
 if ev=="GROUP_ROSTER_UPDATE" or ev=="GUILD_ROSTER_UPDATE" then
  if not G.rosterQueued then
   G.rosterQueued=true
   C_Timer.After(.35,function() G.rosterQueued=false;G.updateRoster() end)
  end
 elseif ev=="CHAT_MSG_GUILD" or ev=="CHAT_MSG_GUILD_DISCORD" then
  local msg=...
  if readable(msg) then G.chat(msg) end
 end
end
local f=CreateFrame("Frame")
f:SetScript("OnEvent",event)
for _,ev in ipairs({"ADDON_LOADED","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PLAYER_GUILD_UPDATE",
 "GROUP_ROSTER_UPDATE","GUILD_ROSTER_UPDATE","PLAYER_LEVEL_UP","INITIAL_CLUBS_LOADED","CLUB_ADDED","CLUB_UPDATED",
 "CHAT_MSG_ADDON","CHAT_MSG_GUILD","CHAT_MSG_GUILD_DISCORD"}) do
 if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(ev) then f:RegisterEvent(ev) end
end
SLASH_MOOGROUPER1="/mg"
SLASH_MOOGROUPER2="/moogrouper"
function G.command(msg)
 msg=(msg or ""):match("^%s*(.-)%s*$"):lower()
 if G.locked() then return G.say(L.IN_COMBAT) end
 if msg=="calendar" or msg:match("^calendar%s") then
  if G.demo then return G.say(L.EXIT_PREVIEW_CALENDAR) end
  if not G.db then return G.say(L.NO_SAVE) end
  G.checkGuild()
  if not G.s then return G.say(G.identityReason) end
  if not G.feature("G7") then return G.say(L.PLUS_ONLY) end
  return G.calendarTest(msg:sub(9):match("^%s*(.*)$"))
 end
 if msg=="plus" then return G.plusIntro() end
 if msg=="status" then
  if G.demo then return G.say(L.EXIT_PREVIEW_GUILD) end
  if not G.db then return G.say(L.NO_SAVE) end
  G.checkGuild()
  if not G.s then return G.say(G.identityReason) end
  return G.syncStatus()
 end
 if G.demo then G.window:Hide();return end
 if msg=="demo" then return G.preview() end
 if not G.db then return G.say(L.NO_SAVE_HELP) end
 G.checkGuild()
 if msg=="sync" or msg:match("^sync%s") then
  if not G.s then return G.say(G.identityReason) end
  local name=msg:match("^sync%s+(.+)$")
  if name then
   if not G.feature("H4") then return G.say(L.PLUS_ONLY) end
   G.updateRoster()
   if not G.runPlus("whisper",G,name,splitName,lookupFirst) then G.say(L.PLUS_ONLY) end
  end
  return G.request(true)
 end
 if not G.window then G.build() end
 if G.window:IsShown() then G.window:Hide();return end
 G.window:Show()
 G.draw()
 if G.s then G.request() end
end
SlashCmdList.MOOGROUPER=G.command
