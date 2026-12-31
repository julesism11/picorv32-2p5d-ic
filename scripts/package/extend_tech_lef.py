#!/usr/bin/env python3
"""Generate an educational RDL extension of the installed SKY130HD tech LEF.

This is not a qualified manufacturing technology. Do not overwrite the PDK.
"""
import argparse
import re
from pathlib import Path

RDL_LAYERS = """\
# BEGIN EDUCATIONAL RDL EXTENSION
LAYER RDL_CUT
  TYPE CUT ;
  WIDTH 1.0 ;
  SPACING 1.0 ;
END RDL_CUT

LAYER RDL1
  TYPE ROUTING ;
  DIRECTION VERTICAL ;
  PITCH 4.0 ;
  OFFSET 2.0 ;
  WIDTH 2.0 ;
  SPACING 2.0 ;
END RDL1
# END EDUCATIONAL RDL EXTENSION

"""

# Explicit fixed geometry, rather than a default BEOL routing via.
RDL_VIA = """\
# EDUCATIONAL VIA: met5 to RDL1 (not process-qualified)
VIA VIA_RDL
  LAYER met5 ;
    RECT -1.0 -1.0 1.0 1.0 ;
  LAYER RDL_CUT ;
    RECT -0.5 -0.5 0.5 0.5 ;
  LAYER RDL1 ;
    RECT -1.0 -1.0 1.0 1.0 ;
END VIA_RDL

"""

LAYER_HEADER = re.compile(r"(?m)^[ \t]*LAYER[ \t]+([^\s;]+)[ \t]*$")
VIA_HEADER = re.compile(r"(?m)^[ \t]*VIA[ \t]+([^\s;]+)(?:[ \t]+(?:DEFAULT|GENERATED))*[ \t]*$")


def layers(text):
    """Locate ordinary top-level LEF layer definitions in the ORFS tlef."""
    result = []
    for match in LAYER_HEADER.finditer(text):
        name = match.group(1)
        end = re.compile(rf"(?m)^[ \t]*END[ \t]+{re.escape(name)}[ \t]*$")
        end_match = end.search(text, match.end())
        if not end_match:
            raise ValueError(f"Cannot locate END {name}")
        body = text[match.end():end_match.start()]
        if LAYER_HEADER.search(body):
            raise ValueError(f"Unexpected nested layer declaration at {name}")
        kind = re.search(r"\bTYPE[ \t]+([A-Z]+)[ \t]*;", body)
        if not kind:
            raise ValueError(f"Cannot locate TYPE for {name}")
        result.append((name, kind.group(1), end_match.end()))
    return result


def extend(text):
    old_layers = layers(text)
    names = [name for name, _, _ in old_layers]
    if len(names) != len(set(names)):
        raise ValueError("Duplicate layer names in original tech LEF")
    for name in ("met1", "met2", "met3", "met4", "met5"):
        if name not in names:
            raise ValueError(f"Not the expected SKY130HD technology: missing {name}")
    if {"RDL_CUT", "RDL1"} & set(names) or any(
        m.group(1) == "VIA_RDL" for m in VIA_HEADER.finditer(text)
    ):
        raise ValueError("Technology is already extended; use the original PDK LEF")

    routing = [name for name, kind, _ in old_layers if kind == "ROUTING"]
    if not routing or routing[-1] != "met5":
        raise ValueError("Expected met5 to be the original top routing layer")
    met5_end = next(end for name, _, end in old_layers if name == "met5")
    # Place CUT and ROUTING layers immediately above met5, before any
    # original top non-routing layers (if present).
    out = text[:met5_end] + "\n\n" + RDL_LAYERS + text[met5_end:]
    new_layers = layers(out)
    last_layer_end = new_layers[-1][2]
    # Insert explicit via after every layer has been defined.
    out = out[:last_layer_end] + "\n\n" + RDL_VIA + out[last_layer_end:]
    actual = [name for name, _, _ in layers(out)]
    idx = actual.index("met5")
    if actual[idx:idx+3] != ["met5", "RDL_CUT", "RDL1"]:
        raise ValueError("Unexpected extended layer order")
    if [x for x in actual if x not in {"RDL_CUT", "RDL1"}] != names:
        raise ValueError("Original layer order was not preserved")
    return out, names, actual


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Unmodified platform technology LEF")
    parser.add_argument("output", type=Path, help="New extended technology LEF")
    args = parser.parse_args()
    if args.source.resolve() == args.output.resolve() or (
        args.output.exists() and args.source.samefile(args.output)
    ):
        parser.error("Refusing to overwrite the original technology LEF")
    source = args.source.read_text(encoding="utf-8")
    try:
        result, old_order, new_order = extend(source)
    except ValueError as e:
        parser.error(str(e))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(result, encoding="utf-8")
    print("BASE_LAYER_ORDER:", " -> ".join(old_order))
    print("RDL_LAYER_ORDER:", " -> ".join(new_order))
    print("Wrote:", args.output)


if __name__ == "__main__":
    main()
