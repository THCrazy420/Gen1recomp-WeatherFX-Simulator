#!/usr/bin/env python3
"""S445 mock LOG PARSER test only. No fake/native image files are created."""
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import sys
root=Path(__file__).resolve().parent
spec=spec_from_file_location('native_s445_analyzer',root/'analyze_s445_native_pixel_qa.py')
module=module_from_spec(spec);spec.loader.exec_module(module)
game='crystal'
lines=[]
for case in module.CASES:
    effective = 'UNTESTABLE_PROCEDURAL_ABSENT' if case=='S445_NO_PROCEDURAL_DRAWS' else 'ACTUALLY_SUBMITTED_OR_ABLATED'
    mode = 'host' if case == 'S445_SKY_HOST' else ('gradient-only' if case == 'S445_SKY_GRADIENT' else ('regional-ns-off' if case == 'S445_REGIONAL_NS_NEGATIVE' else 'normal'))
    submitted = 'false' if mode == 'host' else 'true'
    direction = 'false' if mode in ('host','gradient-only') else 'true'
    outcome = 'host-skip' if mode == 'host' else 'mesh'
    attempt=100+len([x for x in lines if x.startswith('WFX_S445_SKY_PAINT')])+1
    lines.append('WFX_S445_SKY_PAINT\t'+game+'\t'+case+f'\tattempt={attempt}\tmode={mode}\toutcome={outcome}\tsubmitted={submitted}\tdirectionalBound={direction}\tdrawBefore={attempt-1}\tdrawAfter={attempt-1+(0 if mode=="host" else 1)}\tnativePixelProof=false')
    lines.append('WFX_S445_LAYER\t'+game+'\t'+case+'\tmode=\tobserve\tactualSourceEvidence=\t'+effective)
    for tag in ('-before','-after'):
        label=case+tag
        lines.append('WFX_S445_SOURCE_STATE\t'+game+'\t'+label+'\towners=cirrus:o1|cirrus:o2|cirrus:o3|cirrus:o4\tweather=CLEAR\tsource=s415:cirrus\tsky=\tdrawFrame=30')
        lines.append('WFX_S445_MATCHED_FRAME\t'+game+'\t'+label+'\townerCount=4')
    lines.append('WFX_DIAGNOSTIC_ORIGINAL_NATIVE\t'+game+'_S445_MATCHED_'+game.upper()+'_real_native_NS_'+case+'.png\t1024\t768')
lines.append('WFX_S445_MATCHED_NATIVE_COMPLETE\t'+game)
log='\n'.join(lines)
valid=module.native_log_gate(log,game)
assert valid['complete'],valid
assert not valid['procedural_layer_testable']
for needle in ('WFX_S445_MATCHED_NATIVE_COMPLETE','WFX_S445_SOURCE_STATE','WFX_S445_SKY_PAINT','WFX_DIAGNOSTIC_ORIGINAL_NATIVE','actualSourceEvidence='):
    truncated='\n'.join(row for row in lines if needle not in row)
    assert not module.native_log_gate(truncated,game)['complete'],needle
changed=log.replace('owners=cirrus:o1|cirrus:o2|cirrus:o3|cirrus:o4', 'owners=cirrus:changed|cirrus:o2|cirrus:o3|cirrus:o4',1)
assert not module.native_log_gate(changed,game)['complete'],'different owner series must veto'
changed=log.replace('source=s415:cirrus','source=s415:cumulus',1)
assert not module.native_log_gate(changed,game)['complete'],'changed live source must veto'
changed=log.replace('weather=CLEAR','weather=STORM',1)
assert not module.native_log_gate(changed,game)['complete'],'weather drift must veto'
changed=log.replace('ACTUALLY_SUBMITTED_OR_ABLATED','INVALID_SILENT_LAYER',1)
assert not module.native_log_gate(changed,game)['complete'],'invalid acknowledgement must veto'
changed=log.replace('crystal_S445_MATCHED_CRYSTAL_real_native_NS_','crystal_S445_MATCHED_YELLOW_real_native_NS_',1)
assert not module.native_log_gate(changed,game)['complete'],'wrong game screenshot marker must veto'
for bad in (
    log.replace('directionalBound=false','directionalBound=true',1),
    log.replace('nativePixelProof=false','nativePixelProof=true',1),
    log.replace('attempt=101','attempt=0',1),
    log.replace('outcome=host-skip','outcome=mesh',1),
):
    assert not module.native_log_gate(bad,game)['complete'], 'bad sky receipt must veto'
print('S445_LOG_ANALYZER_MOCK_CONTRACT_PASS; NO fake native images or screenshots')
