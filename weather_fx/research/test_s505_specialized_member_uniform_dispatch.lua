-- S505 ROM-free LuaJIT regression. Original member data, shader uniform guard
-- and default OFF behaviour, plus no false write acknowledgement.
return function(C)
  local count=0;local function ck(v,desc) count=count+1;assert(v,'S505 '..desc) end
  ck(C._S505SpecializedMemberUniformTrial==false,'default OFF')
  local prev={flag=C._S505SpecializedMemberUniformTrial,
      guard=C._S496ActiveUniformGuardTrial,
      state=C._residentStratiformVolumeState,pairA=C._s494PairA,
      pairB=C._s494PairB,active=C._s496UniformActivity}
  local sends,errors=0,0
  local sh={send=function(self,name,v)
      sends=sends+1
      if name=='s474MemberCount' then errors=errors+1;error('optimized-out shader uniform') end
      return true
    end,
    hasUniform=function(self,name) return name~='s474MemberCount' end}
  C._s494PairA,C._s494PairB=3,5
  C._residentStratiformVolumeState={shader=sh,mesh={},_s493Mode=5}
  C._s496UniformActivity=setmetatable({},{__mode='k'})
  C._S496ActiveUniformGuardTrial=true
  C._S505SpecializedMemberUniformTrial=true
  local yes,reason=C._S505MemberUniformSend(sh,'s474MemberAnatomyTrial',0)
  ck(yes==true and sends==1,'active uniform delivered')
  local no,why=C._S505MemberUniformSend(sh,'s474MemberCount',0)
  ck(no==false and why=='inactive-shader-uniform','nonexistent uniform is not success')
  ck(errors==0 and sends==1,'inactive uniform never sent')
  for i=1,5000 do C._S505MemberUniformSend(sh,'s474MemberCount',0) end
  ck(errors==0 and sends==1,'cached no warnings 5000 repeats')
  C._S505SpecializedMemberUniformTrial=false
  local ok2=C._S505MemberUniformSend(sh,'s474MemberCount',0)
  ck(ok2==false and errors==1 and sends==2,'OFF restores old send semantics')
  C._S505SpecializedMemberUniformTrial=true;C._S496ActiveUniformGuardTrial=false
  C._S505MemberUniformSend(sh,'s474MemberCount',0)
  ck(errors==2 and sends==3,'S502 guard OFF never bypassed')
  C._S496ActiveUniformGuardTrial=true;C._s494PairA=nil;C._s494PairB=nil
  C._residentStratiformVolumeState={shader=sh,mesh={},_s493Mode=nil}
  C._S505MemberUniformSend(sh,'s474MemberCount',0)
  ck(errors==3 and sends==4,'un-specialized code unchanged')
  C._S505SpecializedMemberUniformTrial=prev.flag
  C._S496ActiveUniformGuardTrial=prev.guard
  C._residentStratiformVolumeState=prev.state;C._s494PairA=prev.pairA;C._s494PairB=prev.pairB
  C._s496UniformActivity=prev.active
  return count
end
