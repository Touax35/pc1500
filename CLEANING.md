# How to Clean an Electronic Board Contaminated by Leaked NiCd Battery

NiCd batteries leak potassium hydroxide (KOH), which is alkaline and caustic. Neutralize it with a mild acid, rinse, and dry the board completely.

## Safety
- Wear gloves and eye protection (KOH is caustic).
- Cadmium is a carcinogenic hazard: avoid creating or breathing dust.
- Dispose of dirty towels and swabs promptly.
- Unplug the board and remove the battery before cleaning.

## Materials
- Soft/medium toothbrush, cotton swabs, lint-free cloths
- Plastic or wooden scraper
- White vinegar (or 3% acetic acid)
- Dish soap, distilled water
- 99% isopropyl alcohol (IPA)
- Compressed air
- Optional: fibreglass pencil brush, thinned clear PCB lacquer

## Steps
1. **Dry removal**: Lift crystallized deposits with a soft brush or a plastic/wooden stick. Use a vacuum with a micro attachment to contain debris.
2. **Neutralize**: Apply white vinegar (about 3% acetic acid) with a brush or swab, a small area at a time. It also dissolves copper carbonate deposits.
3. **Scrub**: Use a toothbrush. For stubborn spots, use a fibreglass pencil brush (avoid splinters/dust on eyes and skin). Never use steel wool or emery paper: they leave conductive particles.
4. **Rinse**: Rinse thoroughly with water, ending with distilled water. Check under components and in vias. Soaking for an hour or two is acceptable.
5. **Wash**: Dilute dish soap, then plain water, then distilled water. Shake off water.
6. **IPA wash**: Flood with 99% IPA, scrub, tilt the board so it flows through, and repeat until the runoff is clean.
7. **Dry**: Blow out vias and crevices with compressed air. Then dry about 1 hour in a low oven or on a preheater at ~95 °C (or air-dry for a long time if you prefer a gentler option).

## Afterward
- Corrosion can raise solder's melting point and damage traces. Remove corroded ICs and clean beneath them if needed.
- Inspect for broken traces and repair them.
- After repairs and de-fluxing, optionally seal suspect areas with thin clear PCB lacquer.
- Do not power the board until it is completely dry.
