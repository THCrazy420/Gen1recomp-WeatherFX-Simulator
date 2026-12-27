# S313 private per-ray basal vs original cloud attribution — OFF by default

S312's exact voxel-base continuity corrects a 3D density discontinuity, but native lit Yellow and Crystal show only subtle changes. S313 instruments the SAME ordinary Ns/Cb ordered radiance shader, tracking lower atlas region z<8/32 versus original cloud source z>=8/32: Beer-Lambert optical tau, source visibility after front-to-back attenuation, and lit radiance fraction. True source 3D sampler is reused; no extra ray march, no new volume samples, no new buffers. The partial-volume boundary is smoothly partitioned across approximately two atlas slices.

S313 mode 1 red=lower source optical alpha, green=original source optical alpha, blue=lower fraction of visible source; mode 2 red=lower lit radiance, green=original lit radiance, blue=lower fraction. These are false-color diagnostics, NOT calibrated radiance, new cloud art or physically approved colours.

All QA toggles OFF by default, and mode forcibly disables outside qualified S312 Field 8 atlas. Source integrity and native original Yellow/Crystal required. This test answers whether increased lower material actually affects final pixels. It must not be promoted based on a colourful heatmap.
