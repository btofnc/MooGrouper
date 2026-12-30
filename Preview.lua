local _,G=...
local L=G.L
-- A transient, isolated table replaces the active guild until the window closes.
local keys={"s","db","guild","me","members","invites","presence","live","party","grouped","raid","ready","realm"}
local function name(n) return n.."-Demo" end
function G.preview()
 if not G.window then G.build() end
 G.window:Hide()
 G.demo={}
 for _,k in ipairs(keys) do G.demo[k]=G[k] end
 G.ready,G.grouped,G.raid,G.live=false,false,false,nil
 G.guild,G.me,G.realm=L.PREVIEW,name(L.DEMO_SHIELD),"Demo"
 G.s,G.db,G.members,G.invites,G.presence,G.party=G.newState(),{prefs={}},{},{},{},{}
 local people={
  {L.DEMO_GUARD,L.CLASS_WARRIOR,"WARRIOR"},{L.DEMO_DEER,L.CLASS_DRUID,"DRUID"},{L.DEMO_WINTER,L.CLASS_MAGE,"MAGE"},
  {L.DEMO_WIND,L.CLASS_HUNTER,"HUNTER"},{L.DEMO_BLOSSOM,L.CLASS_PRIEST,"PRIEST"},{L.DEMO_ASH,L.CLASS_ROGUE,"ROGUE"},
  {L.DEMO_PINE,L.CLASS_WARLOCK,"WARLOCK"},{L.DEMO_SKY,L.CLASS_PALADIN,"PALADIN"},{L.DEMO_SUMMER,L.CLASS_MAGE,"MAGE"},
  {L.DEMO_SHIELD,L.CLASS_WARRIOR,"WARRIOR"},{L.DEMO_GLOW,L.CLASS_PRIEST,"PRIEST"},{L.DEMO_STAR,L.CLASS_MAGE,"MAGE"}}
 local function char(i) return name(people[i][1]) end
 local levels={60,57,59,60,58,60,56,60,59,60,42,35}
 for i,p in ipairs(people) do
  local m={class=p[2],file=p[3],online=i~=7,level=levels[i]}
  G.members[char(i)]=m
  if i>=10 then G.s.alts[char(i)]=m end
 end
 G.s.default=char(11)
 local now=G.now()
 local function add(d,delay,leader,role,slots)
  local code="A0"..(22+d)
  local g={d=d,code=code,owner=char(leader),leader=char(leader),id="demo"..code,
   role=role,created=now,at=delay==0 and 0 or now+delay,cap=G.defaultCap(d),extra=0,rev=now,
   signs={},approvals={},review=d==4,note=d==1 and L.DEMO_NOTE or L.DEMO_MEET}
  for i,v in ipairs(slots) do
   local actor=char(v[3] or v[1])
   g.signs[actor]={actor=actor,name=char(v[1]),first=now+i,jobs=tostring(v[2]),rev=now}
   if d==38 and i==1 then
    g.signs[actor].signupNote,g.signs[actor].noteRev=L.DEMO_SIGNUP_NOTE,now
   end
   if g.review and i<=3 then g.approvals[actor]={role=v[2],sign=now} end
  end
  G.s.groups[g.id]=g
 end
 add(1,0,1,1,{{3,3},{4,3},{6,3}})
 add(2,0,2,1,{{5,2},{7,3}})
 add(3,3600,8,1,{{5,2},{4,3},{6,3}})
 add(4,7200,10,1,{{8,2},{3,3},{7,3},{6,3},{9,3}})
 add(5,10800,8,1,{{2,2},{9,3},{12,3,10},{6,3}})
 add(6,86400,5,2,{{4,3},{3,3},{6,3}})
 add(7,90000,10,1,{{5,23},{2,2}})
 add(38,108000,10,1,{{1,1},{2,2},{5,2},{3,3},{4,3},{6,3},{7,3},{8,3},{9,3}})
 -- Sample history is isolated with the rest of the preview guild.
 for i,d in ipairs({4,2,3,1,6}) do
  local ended=now-i*86400
  local lead=i==2 and char(1) or G.me
  local past={id="past"..i,code="H00"..i,d=d,owner=lead,leader=lead,at=ended-300,
   created=ended-3600,role=1,cap="113",extra=0,rev=ended,closed=i~=5,signs={},approvals={},
   note=i==1 and L.DEMO_HISTORY or ""}
  if i~=3 and i~=5 then
   past.departCount=5
   past.final={{name=lead,role=1},{name=char(2),role=2},{name=char(3),role=3},
    {name=char(4),role=3},{name=char(i==2 and 12 or 5),role=3}}
  end
  G.archive(past)
 end
 G.presence[char(9)]={id="*",untilAt=now+3600}
 G.UI.demoTag:Show()
 G.window:Show()
 G.UI.select(1,"demoA023")
end
function G.exitPreview()
 G.UI.demoTag:Hide()
 for _,k in ipairs(keys) do G[k]=G.demo[k] end
 G.demo=nil
 G.UI.id=nil
 G.checkGuild()
 if G.s then G.updateRoster();G.flushSignups();G.flushStages() end
end
