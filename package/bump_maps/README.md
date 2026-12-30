# Conceptual 2.5D bump maps

These are preliminary planning coordinates, NOT a manufactured bump layout,
physical OpenDB insertion, package extraction, or a completed interposer route.

Run from the Git repository root:

```sh
python3 scripts/package/generate_bump_map.py
```

## Design assumptions

| Parameter | Compute die | Memory die |
|---|---:|---:|
| Die width (um) | 419.30 | 812.04 |
| Die height (um) | 419.30 | 812.04 |
| Array | 12 x 12 | 12 x 12 |
| Center-to-center pitch (um) | 30 | 30 |
| Nominal bump diameter (um) | 15 | 15 |
| Minimum die-edge to bump-center margin (um) | 25 | 25 |
| D2D signals | 103 | 103 |
| System ports (clock/reset, and compute trap) | 3 | 2 |
| VDD/VSS | 16/16 | 16/16 |
| Spare sites | 6 | 7 |
| Total sites | 144 | 144 |

Coordinates are in micrometers relative to each die's assumed lower-left
origin. The compute die is left of the memory die, with their vertical centers
aligned. Row zero is at the bottom; column zero faces the other die on both
dies, so compute x decreases as column increases while memory x increases.
The coordinate system is a conceptual common assembly-view convention, not
a finalized face-down placement or mask coordinate convention.

- Compute x = 394.30 - 30 * column; y = 44.65 + 30 * row.
- Memory x = 25.00 + 30 * column; y = 241.02 + 30 * row.
- Corresponding D2D bump IDs carry the same net, with opposite directions.
- Clock and reset are system inputs on both dies, not private D2D signals.
- The compute trap output has no matching memory net.
- VDD and VSS are placeholders for the existing power nets; confirm exact
  net names in the ODB. Spares have empty net names and must remain unconnected.
- The equivalent physical bump IDs/names are to be mapped when an actual bump
  LEF/technology and orientation are selected.

The pitch, diameter, number of PG bumps, and margin are educational assumptions,
not SKY130 or assembly process rules. The memory die's concentrated interface
array does not guarantee adequate die-wide power delivery. Future work must
include bump masters, landing pads, RDL/interposer routing, actual PG connections,
assembly transforms, design-rule checks, and power integrity and EM verification.
