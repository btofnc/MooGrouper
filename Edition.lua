-- Availability is never saved. Re-check when opening a panel or committing an action.
local _,G=...
local L=G.L
function G.feature(id)
 local ok,value=G.runPlus("feature",id)
 return ok and value==true
end
function G.localCharacter(name)
 return name==G.me or G.s and G.s.alts[name]~=nil and G.feature("H5")
end
function G.visibleHistory(h)
 if G.localCharacter(h.owner) then return true end
 if h.status==G.historyCodes.DEPARTED then
  for _,entry in ipairs(h.final) do
   if G.localCharacter(entry.name) then return true end
  end
 end
 return false
end
function G.plusIntro()
 if G.UI and G.UI.editions and G.window and G.window:IsShown() then
  G.UI.editions()
 else
  G.say(G.localVersions())
  G.say(G.plusStatus() and L.PLUS_ENABLED or L.PLUS_ONLY)
 end
end
for op,gate in pairs({calendarStatus="G5",calendarDraft="G4",calendarTest="G7",cleanupCalendar="G6"}) do
 local name,feature=op,gate
 G[name]=function(...)
  if not G.feature(feature) then return end
  local ok,result=G.runPlus("calendar",G,name,...)
  if ok then return result end
 end
end
