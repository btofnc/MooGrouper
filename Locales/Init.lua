local _,G=...
local all=G.locales
local locale=GetLocale and GetLocale() or "enUS"
G.locale=all[locale] and locale or "enUS"
local L=all[G.locale]
if L~=all.enUS then setmetatable(L,{__index=all.enUS}) end
G.L=L

-- The widget instance belongs to this addon. Leave the vendored library intact.
local labels=G.MooWidgets.labels
labels.cancel,labels.choose,labels.empty=L.CANCEL,L.CHOOSE,L.EMPTY

-- Run once per dungeon. Include translated names and abbreviations without
-- changing the visible label, numeric wire ID or the text supplied by players.
function G.dungeonSearch(token,abbr)
 local words={abbr}
 local alias=token:gsub("^D_","ALIAS_")
 for _,strings in pairs(all) do
  if strings[token] then words[#words+1]=strings[token] end
  if strings[alias] then words[#words+1]=strings[alias] end
 end
 return table.concat(words," "):lower()
end
