# S376/S377 corrective source QA (private, OFF default)

- The original S372 unbounded optical-depth taper caused a giant sky arc in Crystal Ns; S376 restricts it to the original physical low wet layer. S372 alone remains a rejected art experiment, flag default OFF.
- S373 yielded no actual visual difference in isolated Cb test because the real VDB's valid StormCell owner appeared in `volumeMode=2`, while detached mode-4 Cb descriptors showed no S88 source. S377 registers the welded, storm-owned source branch to mode 2, still requiring original native VDB+S88 core and StormCell. It never attaches to detached mode 4.
- Both fixes require exact same-code isolated before/after with control all S371 flags already ON; any regression remains vetoed.
