#!/usr/bin/env python3
"""Generate a conceptual, mirrored die-to-die bump map for the 2.5D demo."""
import argparse
import csv
from collections import Counter
from pathlib import Path

N = 12
PITCH_UM = 30.0
DIAMETER_UM = 15.0
EDGE_MARGIN_UM = 25.0  # minimum center-to-die-edge distance
DIE_SIZE = {"compute_die": (419.30, 419.30),
            "memory_die": (812.04, 812.04)}
PG_ROWS = (1, 4, 7, 10)
PG_COLS = (1, 2, 4, 5, 7, 8, 10, 11)

FORWARD = ["mem_valid", "mem_instr"] + [
    f"mem_addr[{i}]" for i in range(32)
] + [f"mem_wdata[{i}]" for i in range(32)] + [
    f"mem_wstrb[{i}]" for i in range(4)
]
REVERSE = ["mem_ready"] + [f"mem_rdata[{i}]" for i in range(32)]
COMMON = FORWARD + REVERSE + ["clk", "resetn"]
FIELDS = ["die", "bump_id", "row", "column_from_facing_edge",
          "x_um", "y_um", "nominal_diameter_um", "net", "type", "direction"]


def assignments():
    # Columns increase inward from the interface edge on BOTH dies.
    mapping = {}
    signal_sites = []
    for c in range(N):
        for r in range(N):
            if r in PG_ROWS and c in PG_COLS:
                mapping[r, c] = ("VDD" if (r + PG_COLS.index(c)) % 2 == 0
                                 else "VSS")
            else:
                signal_sites.append((r, c))
    assert len(signal_sites) == 112
    for site, net in zip(signal_sites, COMMON + ["trap"]):
        mapping[site] = net
    for site in signal_sites[len(COMMON) + 1:]:
        mapping[site] = ""
    return mapping


def build_die(die, mapping):
    width, height = DIE_SIZE[die]
    span = (N - 1) * PITCH_UM
    y0 = (height - span) / 2
    out = []
    for c in range(N):
        for r in range(N):
            if die == "compute_die":
                x = width - EDGE_MARGIN_UM - c * PITCH_UM
            else:
                x = EDGE_MARGIN_UM + c * PITCH_UM
            y = y0 + r * PITCH_UM
            net = mapping[r, c]
            if net == "trap" and die == "memory_die":
                net = ""
            if net == "VDD":
                kind, direction = "POWER", "POWER"
            elif net == "VSS":
                kind, direction = "GROUND", "GROUND"
            elif net in FORWARD:
                kind = "D2D"
                direction = "OUT" if die == "compute_die" else "IN"
            elif net in REVERSE:
                kind = "D2D"
                direction = "IN" if die == "compute_die" else "OUT"
            elif net in ("clk", "resetn"):
                kind, direction = "SYSTEM", "IN"
            elif net == "trap":
                kind, direction = "SYSTEM", "OUT"
            else:
                kind, direction = "SPARE", "NC"
            assert min(x, width - x, y, height - y) >= EDGE_MARGIN_UM - 1e-6
            out.append(dict(die=die, bump_id=f"BUMP_R{r:02}_C{c:02}",
                            row=r, column_from_facing_edge=c, x_um=f"{x:.2f}",
                            y_um=f"{y:.2f}", nominal_diameter_um=f"{DIAMETER_UM:.2f}",
                            net=net, type=kind, direction=direction))
    return out


def validate(maps):
    for die, rows in maps.items():
        counts = Counter(row["type"] for row in rows)
        assert len(rows) == 144
        assert len({row["bump_id"] for row in rows}) == 144
        assert len({(row["x_um"], row["y_um"]) for row in rows}) == 144
        assert counts == Counter(D2D=103, POWER=16, GROUND=16,
                                 SYSTEM=3 if die == "compute_die" else 2,
                                 SPARE=6 if die == "compute_die" else 7)
        assert Counter(row["net"] for row in rows if row["type"] == "D2D") == Counter(FORWARD + REVERSE)
        assert PITCH_UM >= DIAMETER_UM
        print(die, dict(counts))
    compute = {row["bump_id"]: row for row in maps["compute_die"]}
    memory = {row["bump_id"]: row for row in maps["memory_die"]}
    for bid, a in compute.items():
        b = memory[bid]
        if a["type"] == "D2D":
            assert a["net"] == b["net"] and b["type"] == "D2D"
            assert {a["direction"], b["direction"]} == {"IN", "OUT"}
        elif a["net"] == "trap":
            assert b["type"] == "SPARE"
        else:
            assert a["net"] == b["net"]
        # Align assembly centers vertically with memory die bottom at y=0.
        delta_y = (DIE_SIZE["memory_die"][1] - DIE_SIZE["compute_die"][1]) / 2
        assert abs(float(a["y_um"]) + delta_y - float(b["y_um"])) < 1e-6


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    repo = Path(__file__).resolve().parents[2]
    parser.add_argument("--output-dir", type=Path, default=repo / "package/bump_maps")
    args = parser.parse_args()
    mapping = assignments()
    maps = {die: build_die(die, mapping) for die in DIE_SIZE}
    validate(maps)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    for die, rows in maps.items():
        path = args.output_dir / f"{die}.csv"
        with path.open("w", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=FIELDS)
            writer.writeheader()
            writer.writerows(rows)
        print(f"Wrote {path}")


if __name__ == "__main__":
    main()
