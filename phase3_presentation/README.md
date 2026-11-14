# Phase 3 presentation: the IF stage change

Only the 3 files we changed for the presentation. All other design files are the same as before.

- `rtl/baseline/` the old version (Phase 2 branch handling: stall, then flush when taken)
- `rtl/ours/` the new version (what is in our Phase 3 submission now)

To see the change, compare the same file in the two folders, for example
`git diff --no-index rtl/baseline/IF_stage.v rtl/ours/IF_stage.v`

## What changed
- `IF_stage.v`
  - new registers: `alt_inst` (32 bit), `alt_pc` (32 bit), `stall_d` (1 bit)
  - in the branch stall cycle (`hold`): save the next word and its pc in `alt_inst` / `alt_pc`, set pc to the branch target
  - next cycle: taken -> the target word goes to ID; not taken -> `alt_inst` goes to ID, pc = `alt_pc + 4`
  - new output `fetch_inst` = `(stall_d && !resolve_taken) ? alt_inst : inst_in`
- `hazard_unit.v`
  - new input `after_stall`, new output `resolve_taken`
  - `branch_detect = !stall & !after_stall & taken`: a branch right after its stall does not redirect or flush any more
- `cardinal_cpu.v`
  - only wiring: connect `after_stall`, `resolve_taken`, and IF/ID now takes `fetch_inst` instead of `inst_in`

## Result
One polling loop turn (`vld` then `vbnez` on it): 4 -> 3 cycles. Sample program 47 -> 43 cycles.
Cost: 65 flip-flops and one 32-bit mux.
