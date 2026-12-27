-- Exact S632 ambient transform; admitted only for S641 compact Sc owners.
local M={}
local anchor=[=[          for(int tap632=1;tap632<=3;tap632++) {
            float tmp632=0.0;
            float rho632=densityAt(wp+dir632*shadowStep*float(tap632),tmp632);
            tau632[body632]+=max(0.0,rho632)*sigma*shadowStep*1.26;
            if(body632==0){if(tap632==1)su1=rho632;else if(tap632==2)su2=rho632;else su3=rho632;}
          }]=]
local body=[=[          // S642: midpoint quadrature from the scattering point to the
          // actual finite source exit. No opacity or radiance multiplier.
          vec3 e642=max(volumeExtent,vec3(.001));
          vec3 q642=clamp((wp-volumeCenter)/e642,vec3(-1.0),vec3(1.0));
          vec3 v642=dir632/e642;
          vec3 ex642=(vec3(1.0)-sign(v642)*q642)/max(abs(v642),vec3(1e-8));
          float span642=max(0.0,min(ex642.x,min(ex642.y,ex642.z)));
          vec3 cellRate642=abs(v642)*vec3(24.0,12.0,18.0);
          float rate642=max(cellRate642.x,max(cellRate642.y,cellRate642.z));
          // S692. Keep this in the shared source: both the bank and its
          // S654 breakup shader have the same original marchSteps, even if
          // the view ray is stretched or distant. Never shorten the beam.
          float pathCells692=span642*rate642;
          float taps692=clamp(ceil(pathCells692*.75),4.0,12.0);
          if(marchSteps<48.0) {
            bool mid692=marchSteps>=32.0;
            if(body632==2) {
              // S694. Zenith is the diffuse term only. At handheld settings
              // integrate the full path with one midpoint, or two at 24.
              // The Sun and Moon keep their separate low-angle budgets.
              taps692=mid692?4.0:(marchSteps>=24.0?2.0:1.0);
            } else {
              // Long, low Sun/Moon paths resolve narrow shadow features.
              // Ease to the original count as each source approaches the horizon.
              float target692=mid692 ? clamp(pathCells692*.65,5.0,9.0)
                                      : clamp(pathCells692*.50,4.0,7.0);
              float blend692=smoothstep(.30,.62,abs(dir632.y));
              taps692+=blend692*(min(taps692,target692)-taps692);
              // At the 12-step tier only, spend fewer optical samples on
              // short columns. Low-angle paths retain extra intervals.
              // Both parent and fragment integrate the full exit length.
              if(marchSteps<24.) {
                float n697=clamp(pathCells692*.38,2.,4.);
                taps692=mix(taps692,min(taps692,n697),smoothstep(.10,.56,abs(dir632.y)));
              }
            }
          }
          float step642=span642/taps692;
          for(int tap632=0;tap632<12;tap632++) {
            float width692=min(1.0,taps692-float(tap632));
            if(width692<=0.0 || step642<=1e-6) break;
            float tmp632=0.0;
            // A fractional last interval grows from zero, with its own
            // midpoint and length. Sum of the widths is exactly taps692.
            float rho632=densityAt(wp+dir632*step642*(float(tap632)+.5*width692),tmp632);
            tau632[body632]+=max(0.0,rho632)*sigma*step642*width692;
            if(body632==0){if(tap632==0)su1=rho632;else if(tap632==1)su2=rho632;else if(tap632==2)su3=rho632;}
          }]=]
function M.compile(s,bank673)
  if type(s)~='string' then return nil end
  if bank673 and s:find('float mixing673=',1,true) then
    local a='if (abs(volumeMode-4.0)<.25 || abs(volumeMode-6.0)<.25) {'
    local x,y=s:find(a,1,true)
    if x and not s:find(a,y+1,true) then
      s=s:sub(1,x-1)..'if (volumeMode>3.75 && volumeMode<6.25) {'..s:sub(y+1)
    end
  end
  local i,j=s:find(anchor,1,true)
  if not i or s:find(anchor,j+1,true) then return nil end
  return s:sub(1,i-1)..body..s:sub(j+1)
end
return M
