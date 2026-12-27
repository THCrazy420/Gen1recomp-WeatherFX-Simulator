# S302 optical forensic — NOT an art upgrade

Read-only, exactly matched S301 production ray diagnostic. _S302AuditMode 0 by default.
8 modes show actual Cb/Ns optical alphas, Ns-before-Cb, emitted radiance, source lighting, core density, pre/post occlusion and raw original shader colour. Diagnostic outputs bypass ONLY the weather colour remapping, not material extinction; no additional texture sample or change to original R16F frames. Diagnostic mode disables transmittance early out so every finite segment is measured, and must NOT be used for performance comparisons. All data are image-space relative channels, not physical lux. No other mod settings affected. QA compares matched original Yellow+Crystal screen pixels and validates source ownership and OFF/restored state.
