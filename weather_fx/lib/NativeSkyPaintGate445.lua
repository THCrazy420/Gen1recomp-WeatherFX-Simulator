-- S445 private source-only sky paint receipt qualification.
-- A SUCCESSFUL draw submission is NOT proof that pixels appeared in the frame.
-- Never called from gameplay renderer; intended for disposable native QA.
local M={}
local function integer(n) return type(n)=='number' and n==math.floor(n) and n>=0 end
local function modeName(mode) return mode==false and 'normal' or mode end
function M.verify(status,requestedMode,lastAttempt,baselineDirectional)
  local mode=modeName(requestedMode)
  if mode~='normal' and mode~='host' and mode~='gradient-only' and
      mode~='regional-ns-off' then return false,'invalid-requested-sky-mode' end
  local p=type(status)=='table' and status.s445Paint or nil
  if type(p)~='table' or not(integer(p.attempt) and integer(lastAttempt) and
      integer(p.drawBefore) and integer(p.drawAfter)) or
      p.attempt<=lastAttempt then return false,'stale-or-missing-real-paint-attempt' end
  if p.mode~=mode then return false,'sky-paint-mode-mismatch' end
  if p.nativePixelProof~=false then return false,'invalid-source-only-proof-status' end
  if mode=='host' then
    if p.outcome~='host-skip' or p.submitted~=false or
        p.directionalBound~=false or p.drawAfter~=p.drawBefore or
        status.path~='host-s442-isolated' then
      return false,'host-only-skip-not-proven'
    end
  else
    if (p.outcome~='mesh' and p.outcome~='fallback') or
        p.submitted~=true or p.drawAfter~=p.drawBefore+1 or
        status.path~=p.outcome then return false,'current-sky-draw-not-acknowledged' end
    if mode=='gradient-only' then
      if p.directionalBound~=false then return false,'gradient-still-has-directional-shader' end
      if baselineDirectional~=true then return false,'untestable-gradient-baseline-no-directional-shader' end
    elseif (mode=='normal' or mode=='regional-ns-off') and p.directionalBound~=true then
      return false,'normal-sky-missing-directional-binding'
    end
  end
  return true,'FRESH_SKY_PAINT_SUBMISSION_ONLY',{
    attempt=p.attempt,mode=p.mode,outcome=p.outcome,
    submitted=p.submitted,directionalBound=p.directionalBound,
    drawBefore=p.drawBefore,drawAfter=p.drawAfter,nativePixelProof=false}
end
return M
