-- Weather FX S499 -- pure, deterministic resident-volume spatial partition.
-- This module NEVER owns or creates a cloud/StormCell. It only groups the
-- EXISTING source descriptors for opt-in renderer presentation. No camera,
-- clock, global RNG, weather decision or cloud cardinality may enter.
local M={}
function M.coordinates(ix,iz,rxSpan,rzSpan)
  ix=math.floor(tonumber(ix) or 0);iz=math.floor(tonumber(iz) or 0)
  -- Approx. 2 ordinary source grid spans per region: 2..4 source groups in
  -- a typical visible family. Keep contiguous cells stable across map seams.
  local sx=math.max(6,math.floor((tonumber(rxSpan) or 4)*2))
  local sz=math.max(6,math.floor((tonumber(rzSpan) or 4)*2))
  return math.floor(ix/sx),math.floor(iz/sz)
end
function M.key(family,rx,rz)
  assert(family=='cirrocumulus' or family=='altocumulus','S499 partition only for Cc/Ac')
  return family..':s499-source:'..tostring(rx)..':'..tostring(rz)
end
return M
