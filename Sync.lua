local _,G=...
local L=G.L
-- Keep the wire protocol compatible with GuildDungeonGrouper 0.2 clients.
local prefix="GDG_F1"
local queue,queued,lastSync,nextReply,draining={},{},0,0,false
local stats
-- Older builds announce H~057. Keep that form for single digit components.
local hello="H~"..(G.version:match("^%d%.%d%.%d$") and G.version:gsub("%.","") or G.version)
local function readVersion(body)
 local a,b,c=body:match("^H~(%d)(%d)(%d)$")
 if a then return a.."."..b.."."..c end
 return body:match("^H~(%d%d?%d?%.%d%d?%d?%.%d%d?%d?)$")
end
-- readVersion accepts at most three digits per component. Compare
-- numerically so that 0.6.10 outranks 0.6.9. Only cache this guild session.
local function versionRank(v)
 local a,b,c=v:match("^(%d+)%.(%d+)%.(%d+)$")
 return tonumber(a)*1000000+tonumber(b)*1000+tonumber(c)
end
function G.newerVersion()
 if stats and G.s and not G.demo then return stats.newer end
end
function G.memberVersions()
 local entries,different,newer={},0,0
 if not stats or G.demo or not G.s then return entries,different,newer end
 local now=G.now()
 for name,record in pairs(stats.versions) do
  local m=G.members[name]
  if record.untilAt<=now or (m and m.online==false) then
   stats.versions[name]=nil
  else
   entries[#entries+1]=record
   if record.delta~=0 then different=different+1 end
   if record.delta>0 then newer=newer+1 end
  end
 end
 table.sort(entries,function(a,b)
  if (a.delta==0)~=(b.delta==0) then return a.delta~=0 end
  if a.delta~=b.delta then return a.delta<b.delta end
  return a.name<b.name
 end)
 return entries,different,newer
end
local function registration()
 local c=C_ChatInfo
 if not c or not c.RegisterAddonMessagePrefix or not c.SendAddonMessage then return false,L.NO_MESSAGE_API end
 local function registered()
  if not c.IsAddonMessagePrefixRegistered then return end
  local ok,r=pcall(c.IsAddonMessagePrefixRegistered,prefix)
  if ok and type(r)=="boolean" then return r end
 end
 if registered() then return true end
 local ok,r=pcall(c.RegisterAddonMessagePrefix,prefix)
 local verified=registered()
 if verified==true then return true end
 local enum=Enum and Enum.RegisterAddonMessagePrefixResult
 if verified~=false and ok and (r==true or r==0 or r==1 or
    (r~=nil and enum and (r==enum.Success or r==enum.DuplicatePrefix))) then return true end
 return false,L.REGISTER_FAILED..(ok and tostring(r) or "API")..")"
end
local function connect()
 G.ready,stats.error=registration()
 G.syncError=not G.ready
 return G.ready
end
local function pump(delay)
 if draining or not G.ready or G.demo or G.locked() or #queue==0 then return end
 draining=true
 local session=stats
 C_Timer.After(delay or .24,function()
  if stats~=session then return end
  draining=false
  local wait=G.flush()
  pump(wait)
 end)
end
local function member(name)
 return name and name~=G.me and G.members and G.members[name] and G.members[name].online
end
local function packetKey(body,target)
 return target and (target.."\1"..body) or body
end
local function send(body,target)
 -- Every outbound path, including reconnects, guild replies and both
 -- directions of a whisper handshake, passes through this queue.
 if G.testBuild and body:sub(1,2)=="H~" then return end
 local key=packetKey(body,target)
 if G.demo or not G.s or queued[key] then return end
 if #body>245 or #queue>=350 then G.syncError=true;stats.error=L.QUEUE_FULL;return end
 queued[key]=true
 queue[#queue+1]={body=body,tries=0,key=key,target=target}
 pump()
end
-- Only changes made here are mirrored. Never forward packets received from
-- another player or multiply a guild-wide answer by the number of links.
local function mirror(body)
 if not G.s or G.demo then return end
 local now=G.now()
 for name,expires in pairs(stats.links) do
  if expires>now and member(name) then send(body,name) end
 end
end
local function publish(body)
 send(body)
 mirror(body)
end
local function token()
 return tostring(math.random(100000,999999))..tostring(G.now()%10000)
end
local function askPeer(name,manual)
 if not member(name) then return end
 local now=G.now()
 local probe={target=name,token=token(),expires=now+30}
 stats.pending[name]=probe
 if manual then stats.probes.WHISPER=probe end
 stats.due[name]=now+(stats.links[name] and 30 or 600)
 send("T~"..probe.token,name)
end
local function linked(name,now,initiator)
 stats.links[name]=now+120
 -- Stagger renewals; let the initiator refresh the link first.
 stats.due[name]=now+(initiator and 75 or 100)
end
function G.syncRoster()
 if not stats or G.demo or not G.s then return end
 if next(G.members) then
  for name in pairs(stats.versions) do
   if not member(name) then stats.versions[name]=nil end
  end
 end
 for _,items in ipairs({stats.links,stats.pending,stats.due,stats.guildSeen,stats.priority}) do
  for name in pairs(items) do
   if not member(name) then items[name]=nil end
  end
 end
end
local function guildWorking(now)
 for name,seen in pairs(stats.guildSeen) do
  if member(name) and seen>now-135 then return true end
 end
 return false
end
-- One roster candidate per tick, with no SavedVariables or recursive timers.
function G.discover()
 if not G.s or G.demo or not G.ready or G.locked() or #queue>=12 then return end
 local now=G.now()
 if now<stats.startAt then return end
 local fallback=not guildWorking(now)
 local chosen,best
 for name in pairs(G.members) do
  if member(name) then
   local pending=stats.pending[name]
   if pending and pending.expires<=now then stats.pending[name]=nil;pending=nil end
   local expires=stats.links[name]
   if expires and expires<=now then stats.links[name]=nil;expires=nil end
   local due=stats.due[name] or 0
   if not pending and (stats.priority[name] or (due<=now and (fallback or expires))) then
    local score=stats.priority[name] and -1 or expires and (expires-now) or 200
    if not best or score<best then chosen,best=name,score end
   end
  end
 end
 if chosen then
  stats.priority[chosen]=nil
  askPeer(chosen)
 end
end
local transient={[3]=true,[8]=true,[9]=true,[10]=true,[11]=true}
local reasons={[1]=L.BAD_PREFIX,[2]=L.BAD_CONTENT,[3]=L.THROTTLED,[4]=L.BAD_CHANNEL_TYPE,
 [7]=L.BAD_CHANNEL,[8]=L.CHANNEL_LIMIT,[9]=L.GENERIC_ERROR,[10]=L.GUILD_NOT_READY,[11]=L.ADDON_PAUSED}
function G.flush()
 if G.demo or G.locked() or not G.ready or #queue==0 then return end
 local packet=queue[1]
 local body=packet.body
 if packet.target and not member(packet.target) then
  queued[packet.key]=nil
  stats.lastFailure=L.OFFLINE_PEER
 end
 if packet.target and body:sub(1,2)=="T~" then
  local probe=stats.pending[packet.target]
  if not probe or probe.expires<=G.now() or body~="T~"..probe.token then queued[packet.key]=nil end
 elseif packet.target and (stats.links[packet.target] or 0)<=G.now() then
  queued[packet.key]=nil
 end
 if queued[packet.key] then
  local target=packet.target and G.gameName(packet.target)
  local ok,result=pcall(C_ChatInfo.SendAddonMessage,prefix,body,target and "WHISPER" or "GUILD",target)
  local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0
  if not ok or (type(result)=="number" and result~=success) or result==false then
   G.syncError=true
   stats.error=ok and (reasons[result] or L.SEND_ERROR..tostring(result)) or L.SEND_FAILED
   if packet.tries<3 and (not ok or result==false or transient[result]) then
    packet.tries=packet.tries+1
    return 2^(packet.tries-1)
   end
   stats.lastFailure=stats.error
  else
   stats.sent=stats.sent+1
   stats.error=nil
   G.syncError=false
  end
  queued[packet.key]=nil
 end
 table.remove(queue,1)
end
function G.startSync()
 queue,queued,lastSync,nextReply,draining={},{},0,0,false
 stats={sent=0,received=0,peers={},versions={},groups=0,requests={},lastManual=0,
  events=0,echoes=0,unknown=0,unknownGroups=0,invalid=0,links={},probes={},answered={},whispers=0,
  startAt=G.now()+6,pending={},due={},guildSeen={},priority={},partyIDs={},earlyNotes={},earlyGrants={}}
 G.ready=false
 G.request()
 local session=stats
 if not G.ready then
  C_Timer.After(4,function()
   if session==stats and G.s and not G.ready and not G.demo and not G.locked() then G.request() end
  end)
 end
end
function G.request(manual,target)
 if manual and target and not G.feature("H4") then return G.say(L.PLUS_ONLY) end
 if G.demo then return G.say(L.PREVIEW_LOCAL) end
 if not G.s or G.locked() then return end
 if target and not member(target) then return end
 local now=G.now()
 local reconnect=not G.ready
 if (reconnect or manual) and not connect() then
  if manual then G.say(L.GUILD_CHANNEL..stats.error) end
  return
 end
 pump()
 if not reconnect and now-(manual and stats.lastManual or lastSync)<(manual and 5 or 20) then
  if manual then G.say(L.REQUEST_SENT) end
  return
 end
 lastSync=now
 if target then
  askPeer(target,manual)
 else
  send("?")
  if reconnect then send(hello) end
 end
 if manual then
  stats.lastManual=now
  if not target then
   local id=token()
   stats.probes.GUILD={token=id}
   send("T~"..id)
   for name,expires in pairs(stats.links) do
    if expires>now then stats.priority[name]=true end
   end
  end
 end
 if not target and (manual or reconnect) then G.shareOwn(true) end
 if manual then G.say(L.QUEUED..(target and L.DIRECT_TO..G.gameName(target) or L.GUILD_SYNC)..L.CHECK_STATUS) end
end
function G.syncStatus()
 local active,mine,peers=0,0,0
 local departed,canceled,expired=0,0,0
 for _,g in pairs(G.s.groups) do
  if G.active(g) then
   active=active+1
   if G.mine(g) then mine=mine+1 end
  elseif g.closed and g.departCount then departed=departed+1
  elseif g.closed then canceled=canceled+1
  else expired=expired+1 end
 end
 for _ in pairs(stats.peers) do peers=peers+1 end
 G.say(G.localVersions()..(G.testBuild and L.SILENT_SUFFIX or ""))
 G.say(G.guild.." · GUILD / "..prefix.." · "..(G.ready and L.REGISTERED or L.UNREGISTERED))
 local connected,waiting,now=0,0,G.now()
 for name,expires in pairs(stats.links) do if expires>now and member(name) then connected=connected+1 end end
 for name,p in pairs(stats.pending) do if p.expires>now and member(name) then waiting=waiting+1 end end
 G.say((L.LINK_STATS):format(guildWorking(now) and L.RESPONDING or L.NOT_RESPONDING,connected,waiting))
 G.say((L.SEND_STATS):format(stats.sent,#queue,stats.events,stats.echoes))
 G.say((L.RECEIVE_STATS):format(peers,stats.received,stats.unknown,stats.unknownGroups))
 G.say((L.GROUP_STATS):format(stats.groups,active,mine))
 G.say((L.CACHE_STATS):format(active+departed+canceled+expired,departed,canceled,expired))
 for _,channel in ipairs({"GUILD","WHISPER"}) do
  local probe=stats.probes[channel]
  if probe then
   local mode=probe.target and (L.DIRECT_TEST..G.gameName(probe.target)) or L.GUILD_TEST
   G.say(mode.." · "..(probe.reply and (L.REPLIED..G.gameName(probe.reply)..L.PAREN_END) or L.NO_REPLY))
  end
 end
 if stats.whispers>0 then G.say(L.DIRECT_RECEIVED..stats.whispers..L.MESSAGE_END) end
 if stats.error or stats.lastFailure then G.say(L.LAST_SYNC_ERROR..(stats.error or stats.lastFailure)) end
 if stats.senderError then G.say(L.UNRECOGNIZED..stats.senderError) end
 if stats.invalid>0 then G.say(L.MALFORMED..stats.invalid..L.MESSAGE_END) end
 if stats.reject then G.say(L.IGNORED..stats.reject) end
 if G.ready and peers==0 then G.say(G.feature("H4") and L.AUTO_SYNC_DIRECT or L.AUTO_SYNC) end
end
local function pack(g)
 return table.concat({"G",g.id,g.rev,g.leader,g.d,g.at,g.cap,g.role,g.extra,
  g.review and 1 or 0,g.closed and 1 or 0,g.departCount and g.departCount+1 or g.live and 1 or 0,g.note},"~")
end
-- Older clients see a closed group. New clients also collect its final party.
local function sendFinal(g,target,emit)
 if not g.departCount or type(g.final)~="table" then return end
 emit=emit or send
 for i=2,g.departCount do
  local e=g.final[i]
  if e then emit(table.concat({"F",g.id,g.rev,i,e.name,e.role,g.finishedAt},"~"),target) end
 end
end
local function signPacket(g,e)
 return table.concat({"S",g.id,e.actor,e.rev,e.first,e.name,e.jobs,e.dc and 1 or 0},"~")
end
-- Keep the eight-field S packet intact for older clients. N belongs to
-- exactly one signup revision; an empty note with a revision is a clear.
local function notePacket(g,e)
 if e.noteRev then
  return table.concat({"N",g.id,e.actor,e.rev,e.noteRev,e.signupNote or ""},"~")
 end
end
local function shareSignup(g,e,target)
 send(signPacket(g,e),target)
 local note=notePacket(g,e)
 if note then send(note,target) end
end
local function decision(g,actor,a)
 -- Keep the legacy first approval. Later role changes have their own
 -- sequence because a member's signup does not change when reassigned.
 return table.concat({"A",g.id,actor,a.sign,a.declined and 0 or a.role,a.change},"~")
end
local function attest(g,emit,target)
 if g.owner~=G.me and G.canManage(g) then G.runPlus("prove",G,g,emit,target) end
end
local function share(g,full,target)
 if g.lastManager==G.me then attest(g,send,target) end
 send(pack(g),target)
 if g.owner==G.me then G.runPlus("grants",G,g,send,target) end
 sendFinal(g,target)
 if full and not g.closed then
  for _,e in pairs(g.signs) do shareSignup(g,e,target) end
  for actor,a in pairs(g.approvals) do send(decision(g,actor,a),target) end
 end
end
-- The roster may not be available at PLAYER_LOGIN. Initialize grants for
-- existing runs once after Plus access is established in this guild.
function G.restoreManagement()
 local ready=G.feature("C2")
 if not stats or stats.managing==ready then return end
 stats.managing=ready
 G.live=nil
 for id,g in pairs(G.s.groups) do
  if G.active(g) then
   if g.live and G.canManage(g) and (not G.live or g.rev>G.s.groups[G.live].rev) then G.live=id end
   if ready and (g.owner==G.me or g.lastManager==G.me and G.canManage(g)) then share(g,true) end
  end
 end
end
function G.shareOwn(full,target)
 if not G.s or G.demo then return end
 for _,g in pairs(G.s.groups) do
  if G.canManage(g) and (G.active(g) or (full and g.closed and G.expiry(g)>G.now())) then
   share(g,full,target)
  elseif full and G.active(g) then
   for actor,e in pairs(g.signs) do if G.localCharacter(actor) then shareSignup(g,e,target) end end
  end
 end
end
-- An announcement is only a hint. Request the original record rather than
-- synthesizing roles, timestamps or ownership from public chat.
function G.announcementSeen(code,sender)
 if G.demo or not G.s or #code>8 then return end
 local g=G.byCode(code)
 if sender==G.me and g and G.canManage(g) then
  if G.announcementRemaining(g)==0 then g.lastPost=G.now() end
  share(g,true)
  G.refresh()
 elseif not g and sender~=G.me and G.now()>=(stats.requests[code] or 0) then
  local session=stats
  stats.requests[code]=G.now()+5
  C_Timer.After(.5+math.random(),function()
   if stats~=session or not G.s or G.demo or G.byCode(code) then return end
   send("Q~"..code)
   -- Older clients only understand a full request. Respect its usual cooldown.
   C_Timer.After(4,function()
    if stats==session and G.s and not G.demo and not G.byCode(code) then
     if member(sender) then stats.priority[sender]=true end
     G.request()
    end
   end)
  end)
 end
end
function G.guildHeartbeat()
 send(hello)
end
local function answer()
 G.guildHeartbeat()
 G.runPlus("shareRequests",G,send)
 for _,g in pairs(G.s.groups) do
  if G.expiry(g)>G.now() then share(g,true) end
 end
 G.report()
end
local function nextRev(old) return math.max(G.now(),(old or 0)+1) end
function G.save(g)
 if G.locked() or not G.s then return L.CANNOT_EDIT end
 local previous=g.id and G.s.groups[g.id]
 if g.id then
  if not previous or g.owner~=previous.owner or g.rev~=previous.rev or not G.canManage(previous) then return L.CANNOT_EDIT end
  if g.departCount and not G.canDepart(previous) then return L.OWNER_START end
  g.tickets=previous.tickets
 elseif g.owner~=G.me then return L.CANNOT_EDIT end
 if not G.feature("B12") and ((previous and (g.extra or 0)~=(previous.extra or 0)) or (not previous and (g.extra or 0)~=0)) then return L.PLUS_ONLY end
 if not g.id and (g.expires or g.pending) and not G.feature("E3") then return L.PLUS_ONLY end
 if g.leader~=G.me and (not previous or g.leader~=previous.leader) and not G.feature("C1") then return L.CREATE_AS_CURRENT end
 if (not previous or previous.leader~=g.leader) and g.leader~=G.me and not G.s.alts[g.leader] then return L.CHOOSE_CHARACTER end
 if type(g.at)~="number" or g.at<0 or g.at>4102444800.0 then return L.INVALID_TIME end
 -- Gathering, extending and closing an existing group remain possible
 -- after the scheduled time. Only a new time must be in the future.
 if g.at~=0 and g.at<=G.now() and (not previous or previous.at~=g.at) then
  return L.PAST_TIME
 end
 local why=G.check(g)
 if why then return why end
 if g.id then
  if not G.active(previous) then return L.RUN_ENDED end
 else
  g.created=g.created or G.now()
  G.s.serial=G.s.serial+1
  if not g.code then
   repeat
    g.code=string.format("%c%03d",math.random(65,90),math.random(0,999))
   until not G.byCode(g.code)
  elseif G.byCode(g.code) then return L.DUPLICATE_CODE end
  g.id=g.owner.."@"..g.code..":"..g.created
  g.signs,g.approvals,g.extra=g.pending or {},{},0
  g.pending=nil
 end
 local rev=g.rev
 g.rev=nextRev(rev)
 local wire=pack(g)
 if #wire>245 then g.rev=rev;return L.SHORTEN_NOTE end
 if previous and previous.leader~=g.leader then g.leaderLevel=nil end
 g.lastManager=G.me
 G.s.groups[g.id]=g
 attest(g,publish)
 publish(wire)
 if g.owner==G.me then G.runPlus("grants",G,g,publish) end
 if not g.closed and (not previous or previous.leader~=g.leader) and G.levelFor(g.leader) then G.report(nil,g.leader) end
 if g.closed then
  if G.live==g.id then G.live=nil end
  G.archive(g)
  sendFinal(g,nil,publish)
 end
 if g.expires then
  for _,e in pairs(g.signs) do
   publish(signPacket(g,e))
   G.queueSignup(g,e)
  end
  G.s.inbox[g.code]=nil
  g.expires=nil
 end
 G.refresh()
end
function G.finish(g,rows)
 if G.locked() or not G.s or G.s.groups[g.id]~=g or not G.canManage(g) or not G.active(g) then
  return L.RUN_RECHECK
 end
 if rows then
  if not G.canDepart(g) then return L.OWNER_START end
  if G.live~=g.id or not g.live then return L.START_FIRST end
  local actual=G.departureRows(g)
  if #actual~=#rows then return L.PARTY_CHANGED end
  for i,e in ipairs(actual) do
   if e.name~=rows[i].name or e.role~=rows[i].role then return L.ROSTER_CHANGED end
  end
 end
 local n={}
 for k,v in pairs(g) do n[k]=v end
 n.closed,n.live,n.finishedAt=true,false,G.now()
 n.departCount,n.final=rows and #rows,rows
 local why=G.save(n)
 if why then return why end
 G.report()
end
function G.submit(g,name,jobs,note)
 local old=G.ownEntry(g)
 if not G.active(g) or G.mine(g) or G.s.groups[g.id]~=g then return L.CANNOT_JOIN end
 if old and old.actor~=G.me then return L.LOGIN_APPLICANT:format(G.short(old.actor)) end
 if not G.s.alts[name] or (jobs~="" and not G.validJobs(jobs)) then return L.ROLE_AND_CHAR end
 if jobs~="" and not G.allowedJobs(g,jobs) then return L.ONE_ONLY end
 if jobs~="" and name~=G.me and not G.feature("C3") then return L.JOIN_AS_CURRENT end
 if jobs=="" then note=nil end
 if note~=nil and not G.validSignupNote(note) then return L.SIGNUP_NOTE_LIMIT:format(G.signupNoteLimit) end
 if note and not note:find("%S") then note=nil end
 local existing=g.signs[G.me]
 -- Approvals and notifications refer to rev. Editing just the note must
 -- leave that identity and the original queue position unchanged.
 local same=old and old.name==name and old.jobs==jobs
 if same and old.signupNote==note then return end
 local rev=same and old.rev or nextRev(existing and existing.rev)
 local e={actor=G.me,name=name,jobs=jobs,rev=rev,first=old and old.first or rev}
 if note or same then
  e.signupNote=note
  e.noteRev=nextRev(same and old.noteRev)
 end
 local signup=signPacket(g,e)
 if #signup>245 then return L.CHAR_LONG end
 local wire=notePacket(g,e)
 if wire and #wire>245 then return L.SHORTEN_SIGNUP_NOTE end
 if same then
  old.noteRev,old.signupNote=e.noteRev,note
 else
  g.signs[G.me]=e
  publish(signup)
  G.report(nil,name)
 end
 if wire then publish(wire) end
 G.refresh()
end
function G.accept(g,actor,role,expected)
 if G.locked() or not G.s or not G.active(g) or not G.canManage(g) or G.s.groups[g.id]~=g then return L.USE_OWNER end
 local e=g.signs[actor]
 if e and e.dc and not G.feature("E4") then return L.PLUS_ONLY end
 if not e or e.jobs=="" or G.declined(g,e) or (expected and expected~=e) then return L.REOPEN_SIGNUP end
 if role==0 then
  if not G.feature("C2") then return L.PLUS_ONLY end
  local prior=g.approvals[actor]
  if not expected or not (g.review or e.dc) or (prior and prior.sign==e.rev) then return L.REOPEN_SIGNUP end
 else
  if not G.roles[role] or not e.jobs:find(tostring(role),1,true) then return L.USE_APPLIED_ROLE end
  local rows,_,free=G.roster(g)
  for _,row in ipairs(rows) do
   if row.actor==actor and row.role==role then return L.ALREADY_ROLE..G.roles[role] end
  end
  if free[role]<1 then return G.roles[role]..L.ADJUST_FIRST end
  if G.busy(e,g) then return L.BUSY_COORDINATE end
 end
 local old=g.approvals[actor]
 -- Zero is wire-only. Older rosters cannot index a fourth role.
 local a=role==0 and {sign=e.rev,declined=true} or {sign=e.rev,role=role}
 if old and old.sign==e.rev then a.change=(old.change or 0)+1 end
 g.approvals[actor]=a
 g.lastManager=G.me
 attest(g,publish)
 publish(decision(g,actor,a))
 G.refresh()
end
local function inOrganizerParty(g)
 if G.party[g.owner] or G.party[g.leader] then return true end
 for name in pairs(g.managers or {}) do if G.party[name] then return true end end
end
function G.report(target,changedName)
 if not G.s then return end
 local id=G.grouped and (G.live or "*") or ""
 -- G.live belongs to the organizer. A signed-up member who joined the
 -- organizer must not be marked as busy in a different party.
 if id=="*" then
  for _,g in pairs(G.s.groups) do
   if g.live and G.active(g) and inOrganizerParty(g) then
    local e=G.ownEntry(g)
    if e and e.name==G.me then
     if id~="*" then id="*";break end
     id=g.id
    end
   end
  end
 end
 local reported={}
 for _,g in pairs(G.s.groups) do
  if G.active(g) then
   local e=G.ownEntry(g)
   if e or G.canManage(g) then
    local actor=e and e.actor or g.owner
    local name=e and e.name or g.leader
    local state={id=id,untilAt=G.now()+95}
    G.presence[actor],G.presence[name]=state,state
    if not reported[name] and (actor==G.me or name==G.me) then
     -- Old clients read only the first three presence fields. Keep the
     -- group and signup packets byte-compatible, including for alts.
     local level=G.levelFor(name)
     local body="P~"..id.."~"..name..(level and "~"..level or "")
     if target then
      send(body,target)
     else
      send(body)
      if not G.demo and (stats.partyIDs[name]~=body or (level and name==changedName)) then
       stats.partyIDs[name]=body
       mirror(body)
      end
     end
     reported[name]=true
    end
   end
  end
 end
end
local function number(s,min,max)
 local v=tonumber(s)
 if v and v==math.floor(v) and v>=min and v<=max then return v end
end
local function changed()
 if G.repaint then return end
 G.repaint=true
 C_Timer.After(.2,function()
  G.repaint=false
  if G.s then G.refresh() end
 end)
end
local function applyNote(g,e,n)
 if e.dc or e.jobs=="" or e.rev~=n.sign or (e.noteRev or 0)>=n.rev then return false end
 if n.sender~=e.actor and e.direct and not G.isManager(g,n.sender) then return false end
 e.noteRev,e.signupNote=n.rev,n.value~="" and n.value or nil
 return true
end
local function receive(t,sender)
 local kind,id=t[1],t[2]
 local now=G.now()
 if kind=="D" or kind=="R" then
  G.runPlus("receiveRequest",G,t,number,changed)
  return
 end
 if kind=="P" then
  if not G.validName(t[3]) or not (id=="" or id=="*" or G.s.groups[id]) then return end
  local level=#t==4 and number(t[4],1,255)
  local state={id=id,untilAt=now+95}
  G.presence[sender]=state
  for _,g in pairs(G.s.groups) do
   local e=g.signs[sender]
   if e and e.name==t[3] then
    G.presence[e.name]=state
    if level then e.level=level end
   end
   if level and G.isManager(g,sender) and g.leader==t[3] then g.leaderLevel=level end
  end
  return changed()
 end
 local owner,code,stamp=id:match("^([^@]+)@([A-Z0-9]+):(%d+)$")
 if not owner or not G.validName(owner) or #code>8 or not number(stamp,1,now+120) then
  if kind=="G" then stats.reject=L.INVALID_GROUP end
  return
 end
 local g=G.s.groups[id]
 if kind=="M" or kind=="V" then
  if g then G.receiveGrant(g,t,sender)
  elseif kind=="M" and sender==owner and #t==3 and not G.s.alts[owner] then
   -- The guild and whisper queues can deliver a grant before its run.
   local pending=stats.earlyGrants
   if #pending>=32 then table.remove(pending,1) end
   pending[#pending+1]=t
  end
  return
 end
 local trusted=sender==owner or g and G.isManager(g,sender)
 if kind=="G" and #t==13 then
  local rev=number(t[3],tonumber(stamp),now+300)
  local direct=trusted or false
  if not rev then stats.reject=L.INVALID_REV;return end
  -- A different character may recover a missing group from a guild cache.
  -- Never replace a local owner's copy, or resurrect an archived group.
  if G.s.alts[owner] and (g or G.s.history[id] or G.s.clearedHistory[id] or owner==G.me or t[11]=="1") then return end
  if g and direct and not g.direct and rev==g.rev and pack(g)==table.concat(t,"~") then
   g.direct,g.source=true,nil
  end
  if g and (g.closed or rev<=g.rev) then return end
  if not direct and g and g.direct then return end
  local n={owner=owner,id=id,code=code,created=tonumber(stamp),rev=rev,leader=t[4],
   d=tonumber(t[5]),at=number(t[6],0,4102444800.0),cap=t[7],role=tonumber(t[8]),
   extra=number(t[9],0,8760),review=t[10]=="1",closed=t[11]=="1",live=t[12]=="1",
   note=t[13],direct=direct,signs=g and g.signs or {},approvals=g and g.approvals or {}}
  if g then n.grants,n.managers=g.grants,g.managers end
  if not direct then n.source=sender end
  if not n.at or not n.extra or G.check(n) or G.expiry(n)<now-86400 then
   stats.reject=L.INVALID_FIELDS;return
  end
  local count=n.closed and number(t[12],2,G.capacity(n.d)+1)
  if count then
   n.departCount=count-1
   n.final={{name=n.leader,role=n.role}}
   n.finishedAt=n.rev
  end
  if g and g.leader==n.leader then n.leaderLevel=g.leaderLevel end
  G.s.groups[id]=n
  for i=#stats.earlyGrants,1,-1 do
   local grant=stats.earlyGrants[i]
   if grant[2]==id then
    G.receiveGrant(n,grant,owner)
    table.remove(stats.earlyGrants,i)
   end
  end
  local own=g and G.ownEntry(g)
  if own then
   if count or (not g.live and n.live and G.active(n)) then
    G.queueStage(n,own)
   elseif n.closed or n.at~=g.at or n.note~=g.note or n.cap~=g.cap or n.d~=g.d or n.review~=g.review then
    G.notice(5,code.." "..G.dungeons[n.d][1]..(n.closed and L.ENDED_NOTICE or L.EDIT_NOTICE))
   end
  end
  if G.grouped and G.ownEntry(n) and (not g or g.live~=n.live) then G.report() end
  if count then G.archive(n) end
  if G.s.inbox[code] then G.runPlus("mergeRequest",G,n,send,signPacket) end
 elseif kind=="F" and #t==7 and g and g.closed and g.departCount and not G.mine(g) then
  local i,role=number(t[4],2,g.departCount),number(t[6],1,3)
  local at=number(t[7],g.created,g.rev)
  if not i or not role or not at or not G.validName(t[5]) or tonumber(t[3])~=g.rev
    or (not trusted and (g.direct or g.final[i])) then return end
  g.final[i]={name=t[5],role=role}
  g.finishedAt=at
  G.archive(g)
  G.flushStages()
 elseif G.active(g) and kind=="N" and #t==6 then
  local actor=t[3]
  local sign,rev=number(t[4],1,now+300),number(t[5],1,now+300)
  if not G.validName(actor) or actor==owner or G.s.alts[actor] or not sign or not rev
    or not G.validSignupNote(t[6]) then return end
  local e=g.signs[actor]
  local n={id=id,actor=actor,sign=sign,rev=rev,value=t[6],sender=sender}
  if not e or e.rev<sign then
   -- Guild and direct copies may arrive in either order. Never create
   -- a signup from a note. Bound the buffer to this guild session.
   local pending=stats.earlyNotes
   if #pending>=32 then table.remove(pending,1) end
   pending[#pending+1]=n
   return
  end
  if not applyNote(g,e,n) then return end
 elseif G.active(g) and kind=="S" and #t==8 then
  local actor=t[3]
  local rev,first=number(t[4],1,now+300),number(t[5],1,now+300)
  local old=g.signs[actor]
  if not G.validName(actor) or not G.validName(t[6]) or actor==owner or G.s.alts[actor]
    or not rev or not first or first>rev or (old and rev<=old.rev)
    or (t[7]~="" and not G.allowedJobs(g,t[7])) then return end
  if sender~=actor and old and old.direct and not trusted then return end
  if t[8]=="1" and G.canManage(g) and not G.feature("E4") then return end
  if actor:match("^DC_") and t[8]~="1" then return end
  if t[8]=="1" and not trusted and not actor:match("^DC_") then return end
  -- Capture the actual role before the vacancy goes to the next member.
  if old and old.jobs~="" and t[7]=="" then G.queueSignup(g,old,true) end
  g.signs[actor]={actor=actor,rev=rev,first=first,name=t[6],jobs=t[7],dc=t[8]=="1",direct=sender==actor}
  if old and old.name==t[6] then g.signs[actor].level=old.level end
  for i=#stats.earlyNotes,1,-1 do
   local n=stats.earlyNotes[i]
   if n.id==id and n.actor==actor and n.sign<=rev then
    applyNote(g,g.signs[actor],n)
    table.remove(stats.earlyNotes,i)
   end
  end
  if not old or old.jobs=="" or G.declined(g,old) then G.queueSignup(g,g.signs[actor]) end
 elseif G.active(g) and kind=="A" and (#t==5 or #t==6) then
  local sign,role=number(t[4],1,now+300),tonumber(t[5])
  local change=number(t[6] or "0",0,2147483647)
  if G.s.alts[owner] or (g.direct and not trusted) or not G.validName(t[3]) or not sign or not change then return end
  if role==0 then
   if change~=0 then return end
  elseif not G.roles[role] then return end
  local e=g.signs[t[3]]
  if e and (sign<e.rev or sign==e.rev and role~=0 and not e.jobs:find(tostring(role),1,true)) then return end
  local old=g.approvals[t[3]]
  if old and (sign<old.sign or sign==old.sign and change<=(old.change or 0) or (not trusted and sender~=g.source)) then return end
  local notify=role==0 and e and e.rev==sign and G.ownEntry(g)==e
  g.approvals[t[3]]=role==0 and {sign=sign,declined=true} or {sign=sign,role=role,change=change>0 and change or nil}
  if notify then G.notice(5,"#"..g.code.."  "..G.short(e.name).."  "..L.DECLINED) end
 else return end
 changed()
end
-- A probe tests the round trip independently of group data. A guild probe
-- can echo a numeric token without a name, never grant access to group data.
local function probeMessage(body,channel,sender)
 local kind,token=body:match("^([TB])~(%d+)$")
 if not token or #token<7 or #token>10 then return end
 local target=channel=="WHISPER" and sender or nil
 local now=G.now()
 if kind=="B" then
  local probe=target and stats.pending[target] or stats.probes.GUILD
  if probe and probe.token==token and probe.target==target and (not probe.expires or probe.expires>now)
    and (sender or not probe.reply) then
   probe.reply=sender or L.NO_SENDER
   if target then
    stats.pending[target]=nil
    linked(target,now,true)
    send(hello,target)
    G.shareOwn(true,target)
    G.report(target)
   end
  end
  return true
 end
 if not target and stats.probes.GUILD and stats.probes.GUILD.token==token then return true end
 local key=target or "GUILD"
 if now>=(stats.answered[key] or 0) then
  stats.answered[key]=now+(target and 5 or 1)
  send("B~"..token,target)
  if target then
   linked(target,now,false)
   send(hello,target)
   G.shareOwn(true,target)
   G.report(target)
  end
 end
 return true
end
local packetNames={G=L.PACKET_RUN,S=L.SIGNUP,N=L.SIGNUP_NOTE,P=L.PACKET_STAGE,Q=L.PACKET_RETRY,H=L.PACKET_REPLY,A=L.ACCEPT,F=L.FINAL_ROSTER,D=L.PACKET_CREATE,R=L.PACKET_PENDING,T=L.PACKET_PROBE,B=L.PACKET_PONG}
function G.receive(tag,body,channel,raw,senderError)
 if tag~=prefix or (channel~="GUILD" and channel~="WHISPER") or G.demo or not G.s then return end
 local sender,why=G.senderName(raw)
 local direct=channel=="WHISPER"
 if direct and not member(sender) then return end
 stats.events=stats.events+1
 if sender==G.me then stats.echoes=stats.echoes+1;return end
 if type(body)~="string" or #body>245 or body:find("[|%z\1-\31\127]") then
  stats.invalid=stats.invalid+1
  stats.reject=L.INVALID_PACKET
  return
 end
 if not sender then
  local kind=body:match("^([A-Z])~")
  stats.unknown=stats.unknown+1
  if kind=="G" then stats.unknownGroups=stats.unknownGroups+1 end
  stats.senderError=(body=="?" and L.PACKET_SYNC or packetNames[kind] or L.PACKET_OTHER).." · "..(senderError or why)
  if not senderError then probeMessage(body,channel,nil) end
  return
 end
 local version=readVersion(body)
 if body:sub(1,2)=="H~" and not version then return end
 local probe=probeMessage(body,channel,sender)
 if direct then
  if not probe and ((stats.links[sender] or 0)<=G.now() or (not version and not body:match("^[GFSANPMV]~"))) then return end
  stats.whispers=stats.whispers+1
 elseif probe or body=="?" or version or body:match("^G~") then
  stats.guildSeen[sender]=G.now()
 end
 stats.received=stats.received+1
 stats.peers[sender]=true
 if probe then return end
 if body=="?" then
  if G.now()>=nextReply then
   nextReply=G.now()+5
   local s=G.s
   C_Timer.After(.25+math.random()*3,function() if G.s==s then answer() end end)
  end
  return
 end
 if version then
  local old=stats.versions[sender]
  stats.versions[sender]={name=sender,version=version,untilAt=G.now()+150,delta=versionRank(version)-versionRank(G.version)}
  if versionRank(version)>versionRank(stats.newer or G.version) then stats.newer=version end
  if not old or old.version~=version then changed() end
  return
 end
 local code=body:match("^Q~([A-Z0-9]+)$")
 if code and #code<=8 then
  queued[body]=nil
  local g=G.byCode(code)
  if g and G.now()>=(stats.requests[code] or 0) then
   stats.requests[code]=G.now()+5
   local session=stats
   C_Timer.After(G.canManage(g) and .05 or .6+math.random(),function()
    if stats==session and G.s and G.byCode(code)==g then share(g,true) end
   end)
  end
  return
 end
 -- Owner grants and proofs only have meaning from their actual sender.
 if not body:match("^[MV]~") then queued[packetKey(body,direct and sender or nil)]=nil end
 local t={}
 for v in (body.."~"):gmatch("(.-)~") do t[#t+1]=v end
 if t[1]=="G" then
  stats.groups=stats.groups+1
  if #t~=13 then stats.reject=L.FIELD_COUNT..#t;return end
 end
 if #t>=2 then receive(t,sender) end
end

-- A Discord display name is not proof of a character's identity.
-- Keep text requests pending until the named organizer explicitly confirms.
function G.chat(body)
 if G.feature("E3") then G.runPlus("chat",G,publish,signPacket,changed,body) end
end
