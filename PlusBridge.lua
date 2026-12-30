-- Public side. Only descriptions, availability and the module interface live here.
local _,G=...
local L=G.L
local provider,failed
local loadedVersion
function G.plusVersion()
 return loadedVersion or L.NOT_LOADED
end
function G.localVersions()
 return L.CORE_VERSION..G.version.."   ·   Plus "..G.plusVersion()
end
local function context()
 if G.demo or not G.s or not G.me or not G.guild then return end
 return G.guild,G.me,G.key
end
-- Each module checks the other's fingerprint. This detects mismatched
-- packages, not modifications made by someone controlling the Lua client.
local function paired(module)
 local digest=G.pairDigest
 if type(digest)~="string" or #digest~=64 or not digest:match("^[0-9a-f]+$") then return false end
 if not module or type(module.accepts)~="function" then return false end
 local ok,accepted=pcall(module.accepts,digest)
 return ok and accepted==true and module.pairDigest==digest
end
local function register(level,module)
 if provider then return false end
 -- A loaded module can be identified locally even when access is denied.
 -- This display value must never authorize an operation or enter GDG_F1.
 local v=type(module)=="table" and module.version
 loadedVersion=type(v)=="string" and #v<=18 and v:match("^[%w.%-]+$") and v or L.UNKNOWN_VERSION
 if level~=1 or type(module)~="table" or type(module.status)~="function"
    or type(module.clear)~="function" or type(module.roster)~="function"
    or type(module.run)~="function" then
  failed="incompatible"
  return false
 end
 if not paired(module) then failed="unpaired";return false end
 failed,provider=nil,module
 return true
end
_G.MooGrouperPlusAPI={
 register=register,context=context,
 isPaired=function(module) return provider~=nil and provider==module and paired(provider) end,
 rosterName=function(raw) return G.senderName(raw,true) end
}
local function call(method,...)
 if not provider then return false,failed or "missing" end
 if not paired(provider) then
  provider,failed=nil,"unpaired"
  return false,failed
 end
 local ok,result,reason=pcall(provider[method],...)
 if not ok then
  provider,failed=nil,"unavailable"
  return false,failed
 end
 return result,reason
end
function G.invalidatePlus()
 if provider then call("clear") end
end
function G.beginPlusRoster()
 if provider then
  G.invalidatePlus()
  if provider then return {} end
 end
end
function G.endPlusRoster(names,complete)
 if names and provider then call("roster",names,complete) end
end
function G.plusStatus() return call("status") end
function G.runPlus(id,...)
 local ok,reason=G.plusStatus()
 if not ok then return false,reason end
 return call("run",id,...)
end
