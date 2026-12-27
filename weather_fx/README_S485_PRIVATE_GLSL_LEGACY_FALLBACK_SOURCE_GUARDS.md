Weather FX 8.5.7 — S485 PRIVATE, NOT PUBLIC, CLOUD ART UNAPPROVED
Research before change: official LÖVE Shader/uniform documentation, Khronos GLSL uniform rules and shader compilation semantics; S484 native Yellow/Crystal reproduction.
Root cause: frontNativeCbValid was only declared with WX_S16_SOURCE_VOLUME, but unconditionally referenced in physical storm-ray helpers.
After fail-closed legacy const 0 addition, the unguarded s401 physical source-overbound also called wxS394ActualSourceHalf, which was only defined for the 3D source shader.
S485 change: in GLSL legacy only, define frontNativeCbValid=0 (no fake storm proof); remove native-only s401 ray-bound expansion from the fallback with a matching preprocessor guard.
Full R16F native shader text differs only by comments and #ifdefs selecting the exact original code. Nothing changes source voxel packing, optics, persistent owners, scenes or active flags.
PROTECTED ROLLBACK S484; protect user-preferred S476, S483, S481/S471/S464/S442; do not touch public 8.5.6.
Integration/native pixel and 24/32/128-ray physical GPU tests remain separate gates.
