-- One CPU sampler for approaching S561 owners. No GPU objects, host APIs,
-- renderer state or live population references cross the thread boundary.
-- Workers use this installation's same voxel sampler, including trial flags
-- already baked into the immutable birth recipe. No host filesystem access.
local V=...
-- Submission/acceptance counters count cloud owners, not host handles.
local M={submitted=0,accepted=0,discarded=0,cancelled=0,failures=0,slices=0,
  managedJobs=0,batches684=0}
local session,draining,blocked
local sources={'CloudSampleJob672','CloudVolumeGenerator414','CloudFormationSystem413','CloudAnatomy531',
 'IceAnatomy564','CloudMorphology575','LayerAnatomy672','ScOwnerMaterial640','ScRollMaterial641',
 'CloudCondensate658','ScMorphMaterial643'}
local worker=[=[
local jobs,answers,stop,code=...
local function run()
  local sample=assert((loadstring or load)(code.CloudSampleJob672,'@weather_fx/lib/CloudSampleJob672.lua'))
  local session={}
  while true do
    local job=jobs:demand(5)
    if not job then return end
    job.code=code
    answers:push(sample(job,stop,session))
    -- The result is already queued. Give this reusable private VM one
    -- incremental step before it waits. Never tune the shared game heap
    -- or pay collection work on the latency-sensitive managed job path.
    job=nil
    if collectgarbage then pcall(collectgarbage,'step',32) end
  end
end
-- Do not propagate a worker exception to the host's threaderror callback.
local ok,why=pcall(run)
if not ok then pcall(answers.push,answers,{error=tostring(why)}) end
]=]
local function source(code,name)
  local src=code[name]
  if not src then
    src=V.mod:read('lib/'..name..'.lua')
    assert(type(src)=='string' and #src>0,'missing sampler '..name)
    if name=='CloudVolumeGenerator414' then
      -- Use the same sampler bytes as foreground generation. No worker
      -- needs to parse or allocate the render-thread scheduler and cache.
      -- Older sources without the boundary still travel as a full module.
      local boundary=src:find('\n%-%- S678_END_CPU_SAMPLER\r?\n')
      if boundary then src=src:sub(1,boundary)..'return M\n' end
    end
    code[name]=src
  end
  return src
end
local function start()
  local job=V.mod and V.mod.job
  if job and not (job.available and job:available()) then
    return nil,'background jobs unavailable'
  end
  local api
  if not job then
    api=love and love.thread
    if not (api and api.newThread and api.newChannel) then return nil,'thread API unavailable' end
  end
  if not (V.mod and V.mod.read) then return nil,'sampler source unavailable' end
  local code={}
  -- Prefer the per-mod sandbox on hosts with mod.job. Older engines can
  -- still use the existing channel worker when they expose it directly.
  if job then return {job=job,code=code} end
  for _,name in ipairs(sources) do source(code,name) end
  local s={jobs=api.newChannel(),answers=api.newChannel(),stop=api.newChannel(),
    thread=api.newThread(worker)}
  s.thread:start(s.jobs,s.answers,s.stop,code)
  return s
end
local function discard(s)
  local e=s.entry
  if e then
    if e._s669Ticket==s.ticket then e._s669Ticket=nil end
    M.discarded=M.discarded+1
    s.entry=nil
  end
end
local function disconnect()
  local s=session
  session=nil
  if not s then return end
  discard(s)
  if s.second then discard(s.second);s.second=nil end
  -- Neither disabling the trial nor changing save slots may wait on a join.
  -- Isolate each session with fresh anonymous channels, even if IDs repeat.
  if s.job then
    if s.handle then pcall(s.job.release,s.job,s.handle) end
    return
  end
  draining=s.thread
  pcall(s.stop.push,s.stop,true)
  pcall(s.jobs.clear,s.jobs)
  pcall(s.jobs.push,s.jobs,false)
end
function M.close()
  disconnect()
  blocked=nil
end
local function failed(why)
  disconnect()
  blocked=tostring(why)
  M.failures=M.failures+1
  print('[WX-S669] using foreground generation: '..blocked)
end
local function cancel(s)
  if not s.cancelled then
    s.cancelled=true
    if s.entry._s669Ticket==s.ticket then s.entry._s669Ticket=nil end
    M.cancelled=M.cancelled+1
    -- A host job cannot be stopped. Keep its sole slot occupied until it
    -- finishes, dropping the answer when the owner is no longer eligible.
    if not s.job then s.stop:push(true) end
  end
end
function M.supersede(e)
  local s=session
  if s and s.entry~=e then s=s.second end
  if s and s.entry==e and e then
    local ok,why=pcall(cancel,s)
    if not ok then failed(why) end
  end
end
local function nonnegative(n)
  return type(n)=='number' and n>=0 and n<math.huge
end
local function validMaterial(m,e)
  if type(m)~='table' or m.samples~=e._s446ExpectedCells or
     not nonnegative(m.occupied) or m.occupied>m.samples or m.occupied%1~=0 or
     not nonnegative(m.peak) or not nonnegative(m.mass) or m.columnMass~=nil then
    return false
  end
  -- A worker returns only occupied count, occupied mass and total mass.
  -- Check the .12 threshold on both sides and the independent voxel sum.
  local n,tol=e.dims[1]*e.dims[3],math.max(1,m.mass)*1e-8
  local count,sum,total=m.columnCount690,m.columnSum690,m.columnTotal690
  local a,b=m.firstLayer690,m.lastLayer690
  if not nonnegative(a) or not nonnegative(b) or a%1~=0 or b%1~=0 or a>b or b>e.dims[2] or
     (a==0)~=(b==0) or (a==0)~=(m.peak<.5/1024) then return false end
  return nonnegative(count) and count%1==0 and count<=n and
    nonnegative(sum) and nonnegative(total) and math.abs(total-m.mass)<=tol and
    sum+tol>=.12*count and sum<=m.peak*e.dims[2]*count+tol and
    sum<=total+tol and total-sum<=(n-count)*.12+tol
end
-- Validate both results before changing either entry. A superseded owner
-- leaves its sibling eligible. A broken packet cannot publish half a batch.
local function check(s,data,entries)
  local e=s.entry
  assert(e and type(data)=='table' and s.ticket==data.ticket,'unexpected cloud result')
  if data.cancelled or s.cancelled or e._s669Ticket~=s.ticket or entries[e.key]~=e
     or e.state~='building' or e.phase~=1 or e.layer~=1 then return false end
  assert(data.key==e.key and type(data.material)=='table','wrong recipe')
  for age=1,2 do
    assert(validMaterial(data.material[age],e) and
      type(data[age])=='string' and #data[age]==2*e._s446ExpectedCells,'invalid cloud payload')
  end
  return true
end
local function stage(s,data,wanted)
  if not wanted then discard(s);return end
  local e=s.entry
  e._s669Ticket=nil
  s.entry=nil
  -- The ordinary main-thread uploader still controls admission, retries,
  -- ownership, residency and all graphics allocations.
  e.partsA,e.partsB={data[1]},{data[2]}
  e._s446Material=data.material
  e.phase,e.layer=3,1
  M.accepted=M.accepted+1;M.slices=M.slices+2*e.dims[2]
end
local function poll(entries)
  local s=session
  if not s then return end
  local e=s.entry
  if e and entries[e.key]~=e then cancel(s) end
  local second=s.second
  if second and entries[second.entry.key]~=second.entry then cancel(second) end
  local data
  if s.job then
    if not s.handle then return end
    local reply=s.job:poll(s.handle)
    if reply.status=='pending' then return end
    s.job:release(s.handle)
    s.handle=nil
    assert(reply.status=='ok',reply.err or 'cloud job failed')
    data=assert(reply.result,'missing cloud job result')
  else
    data=s.answers:pop()
    if not data then
      if s.thread:isRunning() then return end
      -- A worker can finish between pop and isRunning. Drain its last result.
      data=s.answers:pop()
      if not data then
        disconnect()
        return
      end
    end
  end
  if data.error then error(data.error) end
  local wanted=check(s,data,entries)
  if second then
    local other=check(second,data.second684,entries)
    stage(second,data.second684,other)
    s.second=nil
  else assert(data.second684==nil,'unexpected second cloud') end
  stage(s,data,wanted)
end
function M.poll(entries)
  if not session then return end
  local ok,why=pcall(poll,entries)
  if not ok then failed(why) end
end
function M.available()
  return not blocked and not (session and session.entry)
end
-- S676. Each managed job starts a fresh sandbox. Send the production
-- sampler and only the code paths reachable by this immutable recipe.
-- The reusable channel VM still receives the full set once at startup.
local function samplerSources(all,r,code)
  code=code or {}
  local function include(name) code[name]=source(all,name) end
  include('CloudSampleJob672')
  include('CloudVolumeGenerator414')
  if r._s658 then include('CloudCondensate658') end
  if r._s672 then
    include('LayerAnatomy672')
    include('CloudMorphology575')
  elseif r._s640Sc then
    local sc=r._s640Sc
    include(sc.is643 and 'ScMorphMaterial643' or sc.is641 and 'ScRollMaterial641' or 'ScOwnerMaterial640')
  elseif r._s564Ice then
    include('IceAnatomy564')
  else
    include('CloudAnatomy531')
  end
  return code
end
-- The host recursively copies every table, including aliased rolls.
-- These compact samplers only use their baked columns. Keep birth grammar
-- in the foreground for fallback, and send each baked parameter just once.
local function packet693(r)
  if r._s672 and not r._s658 and not r._s640Sc then
    return {family=r.family,_s531Anatomy=true,_s672=r._s672}
  end
  if r.family=='stratocumulus' and r._s640Sc and not r._s672 then
    if not r._s658 then return {family=r.family,_s531Anatomy=true,_s640Sc=r._s640Sc} end
    if r._s658.roll==r._s640Sc then
      return {family=r.family,_s531Anatomy=true,_s658=r._s658,_roll693=true}
    end
  end
  return r
end
local function submit(e,second)
  if draining then
    if draining:isRunning() then return false end
    draining=nil
  end
  if not session then
    local why
    session,why=start()
    if not session then failed(why);return false end
  end
  local s=session
  local n=M.submitted+1
  local request={ticket=n,key=e.key,recipe=packet693(e.recipe),dims=e.dims}
  if s.job then
    request.code=samplerSources(s.code,e.recipe)
    if second then
      samplerSources(s.code,second.recipe,request.code)
      request.second684={ticket=n+1,key=second.key,recipe=packet693(second.recipe),dims=second.dims}
    end
    local handle,err=s.job:run('lib/CloudSampleJob672.lua',request,{maxSeconds=30})
    if not handle then
      -- Host-wide capacity limits are transient. Leave this entry eligible
      -- for foreground service without disabling future background jobs.
      if type(err)=='string' and (err:find('as many jobs',1,true) or err:find('too many jobs',1,true)) then
        return false
      end
      error(err or 'could not start cloud job')
    end
    s.handle=handle
    M.managedJobs=M.managedJobs+1
    if second then
      second._s669Ticket=n+1
      s.second={entry=second,ticket=n+1,job=s.job}
      M.batches684=M.batches684+1
    end
  else
    s.stop:clear()
    s.jobs:push(request)
  end
  s.entry,s.ticket,s.cancelled=e,n,false
  e._s669Ticket=n
  M.submitted=second and n+1 or n
  return true
end
local function eligible(e)
  return e and not e._s669Ticket and e.state=='building' and e.phase==1 and
      e.layer==1 and e.recipe._s531Anatomy and not e.recipe._s541Tile
end
function M.pairing684()
  return M.available() and V.mod and V.mod.job and (not session or session.job==V.mod.job)
end
function M.offer(e,second)
  if not (M.available() and eligible(e)) then return false end
  if second and (not M.pairing684() or second.key==e.key or not eligible(second)
      or e._s446ExpectedCells~=48*36*24 or second._s446ExpectedCells~=48*36*24) then return false end
  local ok,submitted=pcall(submit,e,second)
  if not ok then failed(submitted);return false end
  return submitted
end
function M.stats()
  return {submitted=M.submitted,accepted=M.accepted,discarded=M.discarded,
    cancelled=M.cancelled,failures=M.failures,slices=M.slices,disabled=blocked,
    busy=session and session.entry~=nil or false,managedJobs=M.managedJobs,batches684=M.batches684}
end
return M
