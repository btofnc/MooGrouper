-- Observe the applicant's actual roster
-- position, including when one of their other characters signed up.
local _,G=...
local L=G.L
G.prefs[13]=L.REMIND_ACCEPT
G.prefs[14]=L.REMIND_ROLE
G.prefs[15]=L.SOUND_DECISION

local function placement(g,e)
 local rows,waiting=G.roster(g)
 for _,row in ipairs(rows) do
  if row.actor==e.actor then return "member",row.role end
 end
 for _,row in ipairs(waiting) do
  if row.actor==e.actor and row.pending then return "review" end
 end
 if g.live and G.busy(e,g) then return "busy" end
 for _,row in ipairs(rows) do if row.name==e.name then return "duplicate" end end
 return "standby"
end

local function announce(g,pref,title,icon,message)
 if G.db.prefs[pref]==false then return end
 local heading=title.."   ·   "..G.dungeons[g.d][1].."  #"..g.code
 G.say(heading.."   "..message)
 G.activityBanner(heading,message,icon)
 if G.db.prefs[15]~=false then G.playAlertSound("placement") end
end

function G.checkAssignments()
 if not G.s or G.demo or G.locked() then return end
 for id,g in pairs(G.s.groups) do
  local e=G.active(g) and not G.mine(g) and G.ownEntry(g)
  local alerts=G.s.alerts[id]
  if not e then
   if alerts then alerts.placement=nil end
  else
   local status,role=placement(g,e)
   alerts=alerts or {}
   G.s.alerts[id]=alerts
   local prev=alerts.placement
   local same=prev and prev.actor==e.actor and prev.rev==e.rev
   if not same or prev.status~=status or prev.role~=role then
    alerts.placement={actor=e.actor,rev=e.rev,status=status,role=role}
    if same and role then
     if prev.status=="review" and g.review then
      announce(g,13,L.ACCEPTED,"flag",L.PLAY_ROLE:format(G.short(e.name),G.roles[role]))
     elseif prev.status=="member" then
      announce(g,14,L.ROLE_CHANGED,"book",L.ROLE_CHANGE:format(G.short(e.name),G.roles[prev.role],G.roles[role]))
     elseif prev.status=="standby" then
      announce(g,6,L.PROMOTED,"bell",L.PROMOTED_AS:format(G.short(e.name),G.roles[role]))
     end
    end
   end
  end
 end
end
