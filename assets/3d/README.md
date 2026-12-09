# Farm 3D Asset Library

This directory is the source-of-truth for reusable 3D farm assets. The target is high-quality, mobile-optimized game art viewed through a fixed elevated top-down camera (matching the reference farm composition, not a flat 2D/isometric illustration).

## Asset rules
- One reusable GLB per prop or character; do not flatten the farm into one model.
- Use real 3D geometry, PBR materials, sensible origins, and consistent world scale (1 unit = 1 metre).
- Environment props should be authored for a camera looking down at roughly 55–65 degrees, with the farm's long axis running vertically on screen.
- Character models must keep animation clips separate: idle, walk, graze/peck, drink, and interaction as applicable.
- Crop models must be separate by species and growth stage.
- Prefer baked/atlas textures and low-to-medium polygon counts; target mobile GPU performance.
- Keep source generators in tools/ and generated GLBs in models/.

## Planned structure
- models/environment: terrain, pond, trees, fences
- models/buildings: barn, farmhouse, silo, greenhouse
- models/livestock: cow, sheep, goat, pig, chicken
- models/crops: species-specific growth-stage models
- models/weather: cloud volumes and reusable effect meshes
- tools: procedural asset generators and validation scripts

## First production batch
The first batch is the environment blockout: terrain patch, red barn, grain silo, deciduous tree, fence section, and pond. These establish scale, materials, and the top-down composition before character and crop production.

Run the generator with Python 3 and trimesh installed:
```bash
python -m pip install trimesh
python assets/3d/tools/generate_environment.py
```

The generator writes individual GLB files to `assets/3d/models/`. They remain separate assets and can be placed/reused by the Three.js scene.
