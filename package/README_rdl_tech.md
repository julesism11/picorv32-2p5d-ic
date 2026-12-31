# Educational RDL technology extension

The installed SKY130HD PDK stays unmodified. The generated TLEF adds
RDL_CUT and RDL1 immediately above met5, plus a fixed VIA_RDL.
All pre-existing layer definitions are retained. Any old non-routing
layer above met5 is retained after RDL1; this is an educational packaging
model, not an electrically/manufacturing-qualified PDK extension.

In the existing GitHub Actions Docker command, after ORFS env.sh has
been sourced and before make:

    export RDL_TECH_LEF=/output/tech/sky130hd_rdl.tlef
    python3 /project/scripts/package/extend_tech_lef.py \
        /OpenROAD-flow-scripts/flow/platforms/sky130hd/lef/sky130_fd_sc_hd.tlef \
        "$RDL_TECH_LEF"
    openroad -exit /project/scripts/package/check_rdl_tech.tcl

If the platform TLEF path differs, inspect the existing ORFS container's
platform config.mk. For now stop at RDL_TECH_CHECK: PASS; no ODB needs
to be changed. The next step is a fresh ORFS run with TECH_LEF pointing
to the generated file and MAX_ROUTING_LAYER=met5. RDL generation should
be validated again from the resulting ODB (set RDL_CHECK_ODB).

The RDL width/pitch/spacing and via geometry are arbitrary starting
assumptions for this demo. No RDL parasitics or qualified spacing,
enclosure, GDS mapping, passivation, materials or EM rules are supplied.
Do not use the result for package manufacturing or signoff. Do not
change the bump landing layer until an ODB with RDL1 is confirmed.

Alternatively (recommended for the first check), use the included
.github/workflows/rdl-tech-check.yml as a separate manual workflow.
On GitHub, go to Actions > RDL Technology Check > Run workflow.
This produces the extended TLEF and checker log as artifacts and avoids
re-running the existing synthesis/floorplan jobs.
