local _,G=...
-- SHA-256 from ForeverWisp, shared by senders and receivers. Format halves
-- separately for Lua runtimes with signed 32-bit integers.
local U=4294967296.0
local function slowBand(a,b)
  a,b=a%U,b%U;local n,p=0,1
  for _=1,32 do local x,y=a%2,b%2;if x==1 and y==1 then n=n+p end;a,b,p=math.floor(a/2),math.floor(b/2),p*2 end
  return n
end
local band=bit and bit.band or slowBand
local function xor2(a,b)return (a+b-2*band(a,b))%U end
local function xor(a,b,c) local n=bit and bit.bxor(a,b) or xor2(a,b);if c then n=bit and bit.bxor(n,c) or xor2(n,c) end;return n end
local function shr(a,n)return bit and bit.rshift(a,n) or math.floor(a%U/2^n) end
local function rotate(a,n)return (shr(a,n)+(a%2^n)*2^(32-n))%U end
local K={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
local function sha256(value)
  if type(value)~='string' or #value>1024 then return end
  local size=#value*8
  local tail=string.char(0,0,0,0,math.floor(size/16777216)%256,math.floor(size/65536)%256,math.floor(size/256)%256,size%256)
  local message=value..string.char(128)..string.rep(string.char(0),(55-#value)%64)..tail
  local H={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
  for offset=1,#message,64 do
    local words={}
    for i=0,15 do local a,b,c,d=message:byte(offset+i*4,offset+i*4+3);words[i]=a*16777216+b*65536+c*256+d end
    for i=16,63 do
      local a,b=words[i-15],words[i-2]
      words[i]=(words[i-16]+xor(rotate(a,7),rotate(a,18),shr(a,3))+words[i-7]+xor(rotate(b,17),rotate(b,19),shr(b,10)))%U
    end
    local a,b,c,d,e,f,g,h=unpack(H)
    for i=0,63 do
      local choice=xor(band(e,f),band(U-1-e,g))
      local majority=xor(band(a,b),band(a,c),band(b,c))
      local t1=(h+xor(rotate(e,6),rotate(e,11),rotate(e,25))+choice+K[i+1]+words[i])%U
      local t2=(xor(rotate(a,2),rotate(a,13),rotate(a,22))+majority)%U
      h,g,f,e,d,c,b,a=g,f,e,(d+t1)%U,c,b,a,(t1+t2)%U
    end
    local values={a,b,c,d,e,f,g,h};for i=1,8 do H[i]=(H[i]+values[i])%U end
  end
  local out={}
  for i=1,8 do out[i]=string.format("%04x%04x",math.floor(H[i]/65536),H[i]%65536) end
  return table.concat(out)
end

-- A grant is scoped to one run and the exact character reported by chat.
-- No roster of character names is broadcast. Only the owner can issue M.
function G.grantTag(id,name,salt)
 return sha256(table.concat({"MG1",id,name,salt},"~")):sub(1,32)
end
function G.isManager(g,sender)
 return sender==g.owner or (g.managers and g.managers[sender]==true)
end
function G.receiveGrant(g,t,sender)
 if not G.active(g) or G.s.alts[g.owner] or #t~=3 then return end
 local value=t[3]
 if not value:match("^[a-f0-9]+$") then return end
 if t[1]=="M" then
  if sender~=g.owner or #value%32~=0 then return end
  g.grants=g.grants or {}
  for i=1,#value,32 do g.grants[value:sub(i,i+31)]=true end
 elseif t[1]=="V" and sender~=g.owner and #value==32 and g.grants and not G.isManager(g,sender) then
  if not g.grants[G.grantTag(g.id,sender,value)] then return end
  g.managers=g.managers or {}
  g.managers[sender]=true
 end
end
function G.canManage(g)
 if not g or not G.s or not G.me then return false end
 if g.owner==G.me then return true end
 if not G.s.alts[g.owner] or not G.s.alts[G.me] then return false end
 local ok,allowed=G.runPlus("manageRun",G,g)
 return ok and allowed==true
end
function G.canDepart(g)
 return G.canManage(g) and g.leader==G.me
end
