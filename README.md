# Lens Ray (`v0.1.0`)

Freeform optical lens & caustic ray gun for macOS — part of the **Arsenal Ray Guns** family (`Mk.VIII Zarkov Coil Disintegrator` · *Flash Gordon Lab*).

## Optical Modes & Curvatures
- **01 REFRACÇÃO** — Look through a random sculpted freeform optical glass surface `h(x, y)` with paraxial Snell refraction `T(x) = x + L(n-1)∇h(x)`, Jacobian optical focusing, and achromatic Fresnel surface sheen.
- **02 CÁUSTICA** — Forward `2×2` ray-splatting caustic projection concentrating real image light into luminous caustic folds and cusps.
- **Curvatures** — `ONDA` (Suave) · `DUNA` (Orgânico) · `CRISTAL` (Cúspide)
- **Desktop Ray Gun (`⌥⌘L`)** — Shoot any image across Desktop and all 4 Finder views.

## Build & Test
```bash
swift test
./Scripts/build-app.sh
```
