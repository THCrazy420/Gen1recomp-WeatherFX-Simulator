# Fixed-mode cirrus at load time

The first-person Olivine save can request a specialized 445,388-byte cloud shader while entering the map. It sets frontVolume to 0.0 and volumeMode to 8.0 in the GLSL itself. The S555 and S556 software-renderer startup path only recognized the 445,380-byte generic source. A Crystal startup trace ended while the original native shader creation was in progress.

The llvmpipe path now recognizes the fixed-mode source by its complete SHA-256 and replays the reflected active uniforms on a specialized material. The native input signature measured 137 active uniforms. The receiver asset is 9,049 bytes with SHA-256 3d0532881c3947c00e937969e8e55fc9c2edb3d5b72eef0a9e9070ac4cc990f3. The two source constants are kept fixed when specializing the draw. The dependency and parity evidence is in the native QA archive. Hardware uses the ordinary program route.

The S556 bounded shader reuse, procedural water-layer optimization and opt-in atmospheric output transfer carry forward. S557's first-person petal geometry, storm eligibility and the default states of all trials carry forward. See S556_MIXED_SKY_RENDERING, the S556 lighting report and the S557 seasonal particle report in this directory for the source and optical context.
