###########################################################################
# EE577B Project Phase 4 - Synthesis, layout and verification of the     #
# Cardinal 16-node CMP (student framework)                                #
#                                                                         #
# Load the course environment first (C shell):                            #
#   % source setup_v1721.csh                                              #
# From bash:                                                              #
#   $ csh -f -c 'source setup_v1721.csh; make syn'                        #
#                                                                         #
#   make test       RTL simulation of the sample program (tb_cardinal_cmp)#
#   make syn        Design Compiler -> netlist/cardinal_cmp.syn.v, .sdc,  #
#                   report/cardinal_cmp.{area,timing,power,qor,...}       #
#   make sta        PrimeTime -> sta/cardinal_cmp_syn.{timing,histogram}  #
#   make sdf        PrimeTime -> netlist/cardinal_cmp.syn.sdf             #
#   make test_syn   post-synthesis simulation with SDF (runs make sdf)    #
#   make lec        Conformal RTL vs netlist -> lec/lec_report1.txt       #
#   make lec_err    erroneous netlist (inverter on node0_memEn) and       #
#                   Conformal -> lec/lec_report2.txt                      #
#   make pnr        Innovus -> pnr/ (stage databases, cardinal_cmp.vo.v), #
#                   timingReports/, clock_report/, summaryReport.rpt     #
#   make pnr_report collect pnr/pnrReport.txt from the Innovus reports    #
#   make pnr_gui    open a saved stage in the Innovus GUI (PNR_STAGE)     #
#   make clean      remove simulation files (keeps netlist/report/pnr)    #
#                                                                         #
# Options:                                                                #
#   CLOCK_PERIOD=15   synthesis clock period (ns), also the simulation    #
#                     clock of test/test_syn                              #
#   PNR_PERIOD=...    place-and-route clock period (default CLOCK_PERIOD) #
#   PNR_UTIL=0.60     core utilization of the floorplan                   #
#   PNR_OPT_PRECTS=drv|1|0  after placement: design-rule fixing (default), #
#                     full timing optimization (hours), or nothing        #
#   PNR_STOP=place    stop after a stage (floorplan place cts route)      #
#   PNR_START=cts     restart at a stage from the database that the       #
#                     previous stage saved in pnr/ (place cts route final)#
#   PNR_TOP=cardinal_cpu_0  place and route one block of the netlist      #
#   PNR_STAGE=cts     stage that make pnr_gui opens (floorplan place cts  #
#                     route final; default final)                         #
#   SYN_STRATEGY=bottomup|flat, SYN_COMPILE=compile|compile_ultra         #
#   PREFIX / EXPECTED / UNORDERED  as in Phase 3 (other program sets)     #
###########################################################################
SHELL := /bin/bash

DESIGN_NAME  = cardinal_cmp
DESIGN_FILES = $(sort $(shell find ./design -name '*.v'))
TB_FILE      = ./tb/tb_cardinal_cmp.v
TOP          = tb_cardinal_cmp
INCLUDE_DIRECTORY = ./include

NETLIST      = ./netlist/$(DESIGN_NAME).syn.v
SYN_SDF      = ./netlist/$(DESIGN_NAME).syn.sdf
SYN_SDC      = ./netlist/$(DESIGN_NAME).syn.sdc
ERR_NETLIST  = ./lec/$(DESIGN_NAME).syn_err.v

# Standard cells (Verilog models for gate-level simulation)
OSU45_LIB_DIR ?= /tools/PDK/NCSU45PDK/FreePDK45/osu_soc/lib/files
CELL_SIM_FILE  = $(OSU45_LIB_DIR)/gscl45nm.v

# DesignWare simulation models (RTL simulation only; synthesis uses
# dw_foundation.sldb). List every DesignWare component your design
# instantiates, as in Phase 3 (for example DW_COMPONENTS += DW_div_pipe).
SYNOPSYS_DC   ?= /tools/synopsys/syn/Y-2026.03
DW_SIM_DIR     = $(SYNOPSYS_DC)/dw/sim_ver
DW_COMPONENTS  = DW_div DW_sqrt DW02_mult DW01_addsub
DW_SIM_FILES   = $(foreach c,$(DW_COMPONENTS),$(DW_SIM_DIR)/$(c).v)

CLOCK_PERIOD ?= 15
PNR_PERIOD   ?= $(CLOCK_PERIOD)
PNR_UTIL     ?= 0.60
PNR_CPUS     ?= 8
PNR_OPT_PRECTS ?= drv
PNR_TOP      ?= cardinal_cmp
PNR_STOP     ?=
PNR_START    ?=
PNR_STAGE    ?= final
PNR_GUI_DB    = $(if $(filter final,$(PNR_STAGE)),pnr/$(PNR_TOP).enc.dat,$(firstword $(wildcard pnr/$(PNR_TOP)_*_$(PNR_STAGE).enc.dat)))
SYN_STRATEGY ?= bottomup
SYN_COMPILE  ?= compile
IN_DELAY     ?= 1.0
export CLOCK_PERIOD SYN_STRATEGY SYN_COMPILE OSU45_LIB_DIR

PREFIX    ?= cmp_test
EXPECTED  ?= expected_dmem
UNORDERED ?= 5:7
DUMP_DIR  ?= dumps
SIM_ARGS   = +PREFIX=$(PREFIX) +DUMP=$(DUMP_DIR)/$(notdir $(PREFIX))
TEST_ARGS  = $(SIM_ARGS) +EXPECTED=$(EXPECTED) $(if $(UNORDERED),+UNORDERED=$(UNORDERED))

NCVLOG_SWITCHES = -STATUS -MESSAGES -UPDATE -INCDIR $(INCLUDE_DIRECTORY) -INCDIR $(DW_SIM_DIR)
NCVLOG_DEFS     = -DEFINE CYCLE_TIME=$(CLOCK_PERIOD) -DEFINE IN_DELAY=$(IN_DELAY)
NCELAB_SWITCHES = -ACCESS +rwc -NCFATAL INVSUP -NCFATAL CUNOTB -NCFATAL CUVMPW \
	-ERRORMAX 5 -UPDATE -MESSAGES -TIMESCALE '1ns/10ps'
NCELAB_SDF      = -NONEG_TCHK -NOWARN CUVWSP
NCSIM_SWITCHES  = -STATUS -NOCOPYRIGHT -MESSAGES -NCFATAL INVSUP -NOWARN DLBRLK \
	-TCL -NOLOG -NOKEY -INPUT ./scripts/runscript_nogui.tcl

LEC = $(CONFORMAL_HOME)/bin/lec -L -NOGui -NOLicwait

.PHONY: all test sim syn sta sdf test_syn lec lec_err pnr pnr_report pnr_gui clean help
all: help

help:
	@sed -n '2,39p' makefile

#--------------------------------------------------------------------------
# RTL simulation (work_rtl/)
#--------------------------------------------------------------------------
test sim: $(DESIGN_FILES) $(TB_FILE)
	@rm -rf work_rtl && mkdir -p work_rtl $(DUMP_DIR) report
	@echo 'DEFINE work_rtl ./work_rtl' > cds_rtl.lib
	@for f in $(DW_SIM_FILES); do ncvlog -CDSLIB cds_rtl.lib $(NCVLOG_SWITCHES) -work work_rtl "$$f" || exit 1; done
	ncvlog -CDSLIB cds_rtl.lib $(NCVLOG_SWITCHES) $(NCVLOG_DEFS) -work work_rtl $(DESIGN_FILES) $(TB_FILE)
	ncelab -CDSLIB cds_rtl.lib $(NCELAB_SWITCHES) work_rtl.$(TOP)
	ncsim -CDSLIB cds_rtl.lib $(NCSIM_SWITCHES) work_rtl.$(TOP) $(if $(filter test,$@),$(TEST_ARGS),$(SIM_ARGS)) | tee report/rtl_sim.log

#--------------------------------------------------------------------------
# Synthesis and static timing analysis
#--------------------------------------------------------------------------
syn:
	@mkdir -p netlist report
	dc_shell -f scripts/cardinal_cmp.tcl -output_log_file report/dc.log

sta: $(NETLIST)
	@mkdir -p sta
	pt_shell -f scripts/sta_cardinal_cmp.tcl | tee sta/pt.log

# SDF for the post-synthesis simulation, written by PrimeTime from the
# netlist and the SDC (see scripts/sdf_from_netlist.tcl for why not by DC)
sdf: $(SYN_SDF)
$(SYN_SDF): $(NETLIST) $(SYN_SDC)
	SDF_NETLIST=$(NETLIST) SDF_SDC=$(SYN_SDC) SDF_OUT=$(SYN_SDF) \
		pt_shell -f scripts/sdf_from_netlist.tcl > report/pt_sdf.log
	@ls -l $(SYN_SDF)

#--------------------------------------------------------------------------
# Post-synthesis simulation (work_syn/)
#--------------------------------------------------------------------------
test_syn: $(NETLIST) $(SYN_SDF) $(TB_FILE)
	@rm -rf work_syn && mkdir -p work_syn $(DUMP_DIR) report
	@echo 'DEFINE work_syn ./work_syn' > cds_syn.lib
	ncvlog -CDSLIB cds_syn.lib $(NCVLOG_SWITCHES) -work work_syn $(CELL_SIM_FILE) $(NETLIST)
	ncvlog -CDSLIB cds_syn.lib $(NCVLOG_SWITCHES) $(NCVLOG_DEFS) -DEFINE SDF_FILE=\"$(SYN_SDF)\" -work work_syn $(TB_FILE)
	ncelab -CDSLIB cds_syn.lib $(NCELAB_SWITCHES) $(NCELAB_SDF) work_syn.$(TOP)
	ncsim -CDSLIB cds_syn.lib $(NCSIM_SWITCHES) work_syn.$(TOP) $(TEST_ARGS) | tee report/syn_sim.log
	@cp -f sdf.log report/syn_sdf.log 2>/dev/null || true

#--------------------------------------------------------------------------
# Logic equivalence checking
#--------------------------------------------------------------------------
lec: $(NETLIST)
	@mkdir -p lec
	LEC_REVISED=$(NETLIST) $(LEC) -Dofile scripts/lec_cardinal_cmp.do -LOGfile lec/lec_report1.txt

# The erroneous netlist is edited by hand (handout Figure 2, README Step 4)
$(ERR_NETLIST):
	@echo "Create $(ERR_NETLIST) first: copy $(NETLIST) and add the inverter on node0_memEn (README, Step 4)." >&2
	@exit 1

lec_err: $(ERR_NETLIST)
	LEC_REVISED=$(ERR_NETLIST) $(LEC) -Dofile scripts/lec_cardinal_cmp.do -LOGfile lec/lec_report2.txt

#--------------------------------------------------------------------------
# Place and route
#--------------------------------------------------------------------------
pnr/$(DESIGN_NAME)_pnr.sdc: $(SYN_SDC) FORCE
	@mkdir -p pnr
	python3 tools/make_pnr_sdc.py $(SYN_SDC) $@ $(PNR_PERIOD) $(PNR_TOP)
FORCE:

pnr/Default.view: scripts/Default.view
	@mkdir -p pnr
	cp scripts/Default.view $@

pnr: $(NETLIST) pnr/$(DESIGN_NAME)_pnr.sdc pnr/Default.view
	$(if $(PNR_START),,@rm -f pnr/innovus.log* pnr/innovus.cmd* pnr/innovus.stdout)
	PNR_NETLIST=$(NETLIST) PNR_VIEW=pnr/Default.view PNR_UTIL=$(PNR_UTIL) PNR_CPUS=$(PNR_CPUS) \
		PNR_OPT_PRECTS=$(PNR_OPT_PRECTS) PNR_STOP=$(PNR_STOP) PNR_START=$(PNR_START) PNR_TOP=$(PNR_TOP) \
		innovus -no_gui -files scripts/cardinal_cmp_pnr.tcl -log pnr/innovus.log < /dev/null $(if $(PNR_START),>>,>) pnr/innovus.stdout 2>&1; \
		grep "PHASE4 PNR" pnr/innovus.stdout

pnr_report:
	python3 tools/make_pnr_report.py --top $(PNR_TOP) --out pnr/pnrReport.txt

# make pnr_gui PNR_STAGE=<stage>: the database saved after that stage
# (pnr/<top>_3_cts.enc.dat ...; final = pnr/<top>.enc.dat)
pnr_gui:
	@test -d "$(PNR_GUI_DB)" || { echo "No saved database for stage '$(PNR_STAGE)' in pnr/ (run make pnr first)" >&2; exit 1; }
	@echo 'restoreDesign $(PNR_GUI_DB) $(PNR_TOP)' > pnr/restore.tcl
	innovus -files pnr/restore.tcl -log pnr/innovus_gui.log

clean:
	@rm -rf work_rtl work_syn cds_rtl.lib cds_syn.lib ncvlog.log ncelab.log \
		ncsim.log ncsim.key sdf.log *.sdf.X netlist/*.sdf.X pnr/*.sdf.X *.diag *.history \
		ncsim.shm .simvision INCA_libs command.log default.svf alib-52 .dc_work \
		pt_shell_command.log innovus.cmd* innovus.log* innovus_temp_* .cadence
	@echo 'clean (netlist/, report/, sta/, lec/, pnr/ and dumps/ are kept)'
