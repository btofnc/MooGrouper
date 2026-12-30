-- Shared discovery controls. They never forward an action to the Plus handler.
local _,G=...
local L=G.L
local U,W=G.UI,G.MooWidgets
local S=W.colors
local function padlock(parent,x,y)
 local function pixel(dx,dy,w,h,color)
  W.rect(parent,x+dx,y+dy,w,h,color or S.gold,"ARTWORK",2)
 end
 pixel(3,0,5,1);pixel(2,1,2,5);pixel(7,1,2,5)
 pixel(0,5,11,8);pixel(5,7,1,4,S.field);pixel(4,7,3,2,S.field)
end
local function hint(self)
 GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
 GameTooltip:SetText(L.PLUS_ONLY,unpack(S.gold))
 GameTooltip:Show()
end
function U.lockedFeature(parent,x,y,w,h,label,id)
 local b=W.button(parent,x,y,w,h,label,hint,"field")
 b.plusInfo=id
 local compact=w<90
 padlock(b,compact and 4 or 10,math.floor((h-13)/2))
 W.place(b.label,b,compact and 15 or 23,0,w-(compact and 15 or 27),h)
 b.label:SetTextColor(unpack(S.muted))
 if compact then b.label:SetFont(STANDARD_TEXT_FONT,12,"") end
 b:HookScript("OnEnter",hint)
 b:HookScript("OnLeave",function() GameTooltip:Hide() end)
 return b
end
