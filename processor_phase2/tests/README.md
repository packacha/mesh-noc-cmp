# Phase 2 Testbench Report (Cardinal Processor)

## 1. Our design

Our processor is a 4 stage pipeline: IF, ID, EX/MEM and WB. The files in `design/` are:

| File | What it does |
|---|---|
| `cardinal_cpu.v` | top level, connects all stages (port list is the given one) |
| `IF_stage.v` | PC register, PC+4, load branch target, hold on stall |
| `if_id_reg.v` | IF/ID register with flush and hold |
| `ID_stage.v` | decoder: function one-hot, WW, PPP byte enables, load/store/branch signals. Illegal instructions are turned into NOP here |
| `register_file.v` | 32 x 64 bit, 2 async read ports, 1 sync write port with 8 byte enables (for PPP), r0 is always 0 |
| `id_exmem_reg.v` | ID/EX-MEM register |
| `EX_MEM_stage.v` | ALU and SFU for all 18 R-type functions, data memory signals. VDIV, VMOD and VSQRT use DesignWare `DW_div` and `DW_sqrt` |
| `exmem_wb_reg.v` | EX-MEM/WB register |
| `WB_stage.v` | selects ALU result or load data (`d_in`), drives the register file write port |
| `forward_unit.v` | forwarding mux from WB, it works byte by byte |
| `hazard_unit.v` | branch decision in ID, branch stall, flush |

How hazards are handled:

- Forwarding is done from WB to ID and from WB to EX. It is per byte, so if the WB instruction only writes some bytes (PPP), the next instruction gets the merged value. Because of this, ALU, load and store operands never stall (also load-use does not stall, the load data is on `d_in` in the WB cycle).
- VBEZ / VBNEZ are resolved in ID. If the branch is taken, PC gets the immediate address and the instruction in IF is flushed (becomes a bubble). There is no delay slot.
- If the instruction in EX writes the register that the branch reads, the branch waits 1 cycle. After that the value comes from the WB to ID forwarding.
- Illegal instructions do nothing (same as VNOP): undefined opcode or function code, VMULEU/VMULOU/VSQEU/VSQOU with WW = 11, and PPP = 101, 110, 111.

## 2. How we test

```
tests/gen_tests.py  ->  tests/<name>/imem.fill  (hex + assembly comment on each line)
                        tests/<name>/dmem.fill
                        tests/<name>/expected_dmem.dump
tests/cardinal.py   =   assembler + simple reference model (no pipeline)
```

1. `tests/cardinal.py` runs a program one instruction at a time, written from the ISA manual, the PPP part of the Phase 2 slides and the README (division by zero, illegal instructions). It gives the expected data memory dump. It gives exactly the same dump as the provided `expected_dmem.dump` for the sample program, and it matches the division by zero table in the README for all WW.
2. Every result in a test program is stored to data memory, so the dump compare checks it. The random programs also store r1 to r31 at the end (locations 97 to 127), so the final register values are checked too.
3. Two testbenches are used:
   - `tb/tb_cardinal_cpu.v` (given, not changed): one program per simulation, `make test`.
   - `tests/tb_regress.v`: runs all programs one after another in one simulation and resets the CPU before each one, like the grading testbench. So each program starts with the old state of the last program inside the pipeline and register file, and this checks that reset really clears everything. It also checks every cycle that `memEn`/`memWrEn` are never X, `memWrEn` is only 1 together with `memEn`, and `pc_out` is word aligned.
4. Mutation test: we put one bug at a time into our RTL and run all tests, to see that the tests can find it (section 5).

## 3. Test programs

| Test | Instructions | Main cases |
|---|---|---|
| `t00_sample` | given sample | VLD/VSD, logic, VADD/VSUB |
| `t01_logic` | VAND, VOR, VXOR, VNOT, VMOV | all WW (result must be same for any WW), all PPP |
| `t02_addsub` | VADD, VSUB | all WW, carry/borrow that would go across a subfield (`FF..+01..`, `7FFF8000..`), all PPP |
| `t03_mul` | VMULEU, VMULOU | WW = b/h/w, max values (`FF x FF`, `FFFF x FFFF`, `FFFFFFFF x FFFFFFFF`), all PPP, WW = 11 must be NOP |
| `t04_shift` | VSLL, VSRL, VSRA | all WW, shift amount 0 to max in each subfield (0-7, 0/1/8/15, 16/31, 63), rB subfields with high bits set (only low 3/4/5/6 bits are used), negative numbers for VSRA, all PPP |
| `t05_rtth` | VRTTH | all WW, all PPP, a non zero rB field is ignored |
| `t06_divmod` | VDIV, VMOD | README example for each WW, divide by 0, 0/0, some subfields zero and some not, divide by 1, divisor bigger than dividend, max/max, all PPP |
| `t07_square` | VSQEU, VSQOU, VSQRT | squares with max values at WW = b/h/w, VSQRT at all WW with 0, 1, perfect squares, `FF..FF` and random values, all PPP, squares with WW = 11 must be NOP |
| `t08_ldst` | VLD, VSD | all 32 registers, load into r0 (no effect), `vsd r0` stores 0, address 0/127/255, store then load back, same address stored many times |
| `t09_hazard` | data hazards | RAW at distance 1/2/3 on rA, rB and both, load-use into ALU and divider, load -> store and ALU -> store with no gap, WAW, chains of PPP partial writes read at distance 1/2, write to r0 must not be forwarded, a 16 instruction dependency chain |
| `t10_branch` | VBEZ, VBNEZ | taken and not taken, the flushed instruction (a store and an ALU write) must have no effect, branch on a register written at distance 1 (stall)/2/3, branch on load data, branch on a partially written register, two branches back to back, branch to a branch, backward loop, branch on r0 |
| `t11_illegal` | illegal words | 17 illegal encodings (undefined opcodes, function `000000`/`010011`/`111111`, multiply/square with WW = 11, PPP 101-111) that target a register with a known value, the value must not change |
| `t20` - `t35` | random | 16 seeds, about 150 random instructions each: all 18 functions, random WW and PPP, operands with zero subfields / all ones / small numbers, random load/store, random illegal words, branches on registers that are often 0, and a backward loop in the even seeds |

`t01` to `t08` and `t11` have no hazards on purpose (each result is stored 3 instructions later and operands are loaded before). So if one of them fails, the problem is the operation itself and not the forwarding. `t09`, `t10` and the random tests are for the hazards.

## 4. Coverage

`python tests/coverage.py` runs all programs on the reference model and counts what is executed (full output is `tests/coverage.txt`).

Number of executed R-type instructions for each WW (all programs together):

| | b | h | w | d |
|---|---|---|---|---|
| vand | 27 | 16 | 24 | 22 |
| vor | 24 | 31 | 25 | 29 |
| vxor | 38 | 30 | 24 | 33 |
| vnot | 28 | 22 | 23 | 23 |
| vmov | 18 | 25 | 24 | 32 |
| vadd | 45 | 23 | 23 | 33 |
| vsub | 38 | 38 | 35 | 75 |
| vmuleu | 41 | 35 | 27 | NOP |
| vmulou | 31 | 23 | 30 | NOP |
| vsll | 27 | 29 | 21 | 29 |
| vsrl | 19 | 22 | 30 | 23 |
| vsra | 35 | 28 | 23 | 31 |
| vrtth | 20 | 25 | 27 | 17 |
| vdiv | 25 | 35 | 39 | 38 |
| vmod | 27 | 33 | 30 | 28 |
| vsqeu | 35 | 26 | 35 | NOP |
| vsqou | 34 | 35 | 26 | NOP |
| vsqrt | 26 | 29 | 26 | 37 |

Other items:

| Item | Count |
|---|---|
| PPP a / u / d / e / o | 1180 / 206 / 192 / 206 / 201 |
| VBEZ taken / not taken | 33 / 78 |
| VBNEZ taken / not taken | 71 / 47 |
| RAW distance 1, 2, 3 for ALU, load and partial (PPP) write into ALU, store and branch | all covered |
| illegal instructions executed | 104 |
| zero divisor subfields | 361 |
| loads into r0 / ALU writes to r0 | 13 / 92 |
| reset between programs with old state | yes (`tb_regress.v`) |

## 5. Mutation test

We changed our RTL in one place at a time (20 different bugs) and ran all 28 programs with ModelSim each time. Every bug made at least one test fail, so the tests can really find these kinds of bugs.

| Bug we put in | Tests that failed |
|---|---|
| No WB->EX forwarding (rA) | t09, random (9 of 16) |
| No WB->EX forwarding (rB / store data) | t09, random (11 of 16) |
| No WB->ID forwarding (rA) | t09, random (9 of 16) |
| No WB->ID forwarding (rB / rD) | t09, t10, random (16 of 16) |
| Forwarding ignores PPP byte enables | t09, t10, random (11 of 16) |
| No branch stall | t10, random (9 of 16) |
| Instruction after taken branch not flushed | t10, random (14 of 16) |
| VBNEZ condition inverted | t10, random (16 of 16) |
| Register file ignores byte enables | t01, t02, t03, t04, t05, t06, t07, t09, random (16 of 16) |
| Register file not cleared by reset | t05, t07, t10, random (16 of 16) |
| Load data not used in WB | t00, t01, t02, t03, t04, t05, t06, t07, t08, t09, t10, t11, random (16 of 16) |
| Store data not forwarded | t09, random (5 of 16) |
| Carry crosses 16-bit subfield | t00, t02, t09, random (3 of 16) |
| 16-bit VSRA done as VSRL | t04 |
| Wrong shift amount bits (8-bit) | t04, t09, random (3 of 16) |
| VMULOU uses even subfields | t03, t09, random (5 of 16) |
| 32-bit VRTTH not swapped | t05, random (5 of 16) |
| VDIV/VMOD 64-bit uses 32-bit result | t06, random (2 of 16) |
| MUL/SQ with WW=11 executed (not NOP) | t03, t07, t11, random (1 of 16) |
| Undefined function 010011 executed as VSQRT | t11 |

## 6. Results

On vlab (viterbi-scf02, NC-Sim from Incisive 15.2, DesignWare models from `/tools/synopsys/syn/Y-2026.03/dw/sim_ver`):

- `make test` with the given program: `TEST PASSED: all 128 memory locations match expected_dmem.dump`, 28 cycles.
- `tests/run_tests.sh` part 1 (`make test` for every test): 28 passed, 0 failed.
- `tests/run_tests.sh` part 2 (`tb_regress.v`): `REGRESSION PASSED: 28 programs, 4462 cycles in total`.

We also got the same result locally with ModelSim and Icarus (they use the simple DW models in `tests/modelsim/dw_sim_models.v`, only for local check).

Cycles from reset release until `00000000` is fetched:

| Test | Cycles | Test | Cycles | Test | Cycles |
|---|---|---|---|---|---|
| t00_sample | 28 | t08_ldst | 86 | t24_random | 202 |
| t01_logic | 174 | t09_hazard | 100 | t25_random | 188 |
| t02_addsub | 160 | t10_branch | 81 | t26_random | 186 |
| t03_mul | 120 | t11_illegal | 71 | t27_random | 157 |
| t04_shift | 208 | t20_random | 198 | t28_random | 190 |
| t05_rtth | 62 | t21_random | 172 | t29_random | 175 |
| t06_divmod | 208 | t22_random | 195 | t30_random | 205 |
| t07_square | 188 | t23_random | 176 | t31_random | 179 |
| | | | | t32_random | 209 |
| | | | | t33_random | 182 |
| | | | | t34_random | 197 |
| | | | | t35_random | 165 |

## 7. How to run

On vlab (viterbi-scf02), from the `processor_phase2` folder:

```
csh -f -c 'source setup_v1721.csh; make test'                # given program
csh -f -c 'source setup_v1721.csh; bash tests/run_tests.sh'  # all tests + regression
```

Other program: `make test IMEM=tests/t04_shift/imem.fill DMEM=tests/t04_shift/dmem.fill EXPECTED=tests/t04_shift/expected_dmem.dump`

Locally: `bash tests/modelsim/run_modelsim.sh` (ModelSim) or `bash tests/run_icarus.sh` (Icarus).

To make the test programs again: `python tests/gen_tests.py`, and `python tests/coverage.py` for the coverage numbers.
