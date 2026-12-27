# S525 optics research (2026-11-07)

WMO primary source: https://cloudatlas.wmo.int/explanatory-remarks-stratocumulus.html
WMO definition: https://cloudatlas.wmo.int/definition-stratocumulus-sc.html
Volumetric rendering explanation: https://jtessen.people.clemson.edu/reports/papers_files/volumerendering.pdf

S524's 33x33 RGBA atlas provides world-owned lower, upper, XZ wet core and peak Y. Shader selects member `sourceRho` via `rho=max(rho,sourceRho)` before multiplying by S519 physical envelope and later family finish. Real opacity uses `1-exp(-opticalSum*volumeOpacity*.46)`, with a further family alpha cap. S524 baseline/strong screenshots were temporally unmatched. The S525 probe collects *on identical shader rays* the pre-envelope selected member gain and the full final view density integral. Red is an UPPER bound on visible member alpha, not final unique optical contribution. Blue is ratio of pre-mask selected tau to final tau and can exceed 1 before clamping. A small RED despite high GREEN indicates the member model rarely wins, suggesting future changes should focus on source density physics and support, not alpha. High RED but little beauty shift implicates attenuation/caps/shading. Still need matched-time and source-stack attribution before promoting art.
