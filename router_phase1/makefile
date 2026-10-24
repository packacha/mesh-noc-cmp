##########################################################################
# This is a general purpose makefile to compile and run                   #
# Cadence NCSIM simulations                                               #
#                                                                         #
# To compile                                                              #
# ----------                                                              #
# %> make                                                                 #
#                                                                         #
# To run simulation in console mode                                       #
# ---------------------------------                                       #
# %> make sim                                                             #
#                                                                         #
# To run simulation in gui mode                                           #
# -----------------------------                                           #
# %> make simg                                                            #
#
# To run synthesis                                                        #
# -----------------------------                                           #
# %> make syn                                                             #
# TO use another TOP module name via commandline, you can use             #
# make TOP=<NewTopModuleName> sim                                         #
# make TOP=<NewTopModuleName> simg                                        #
#                                                                         #
# Directory Stucture                                                      #
# ------------------                                                      #
# This makefile assumes the following directory structure :               #
#                                                                         #
# ./        -- current directory, simulation is going to run from here    #
# ./work    -- Cadence work library to compile the design                 #
# ./design  -- holds all design verilog files                             #
# ./tb      -- holds testbench file(s)                                    #
# ./netlist -- netlists generated from synthesis/Place Route              #
# ./include -- files included in the verilog files using include command  #
# ./scripts -- holds tcl run scripts for simulation control               #
# ./reports -- holds all the reports from simulation                      #
#                                                                         #
###########################################################################
#                                                                          
# Setup environment variables to point the Cadence instal directories      
# and license files etc                                                      


# top level module
DESIGN_NAME = gold_mesh_4x4
TOP = tb_$(DESIGN_NAME)
TOP_SYN = tb_$(DESIGN_NAME)_syn


# List of the design files
DESIGN_FILES = ./design/*.v
SYN_SOURCE_FILE = ./src/$(DESIGN_NAME).v
NETLIST_FILES = ./netlist/$(DESIGN_NAME)_syn.v
SYN_SDF_FILE = ./netlist/$(DESIGN_NAME)_syn.sdf

# List of the testbench files
# compile only the testbench of TOP, e.g. make TOP=tb_gold_router sim
TB_FILES = ./tb/$(TOP).v
TB_SYN_FILES = ./tb/tb_$(DESIGN_NAME)_syn.v

INCLUDE_DIRECTORY = ./include

# GUI simulation script file for pre-synthesis design
SIM_SCRIPT_FILE_GUI = ./scripts/runscript.tcl

# GUI simulation script file for post-synthesis design
SIM_SYN_SCRIPT_FILE_GUI = ./scripts/runscript_syn.tcl

# Non GUI simulation script file for pre-synthesis design
SIM_SCRIPT_FILE_NO_GUI = ./scripts/runscript_nogui.tcl

# Non GUI simulation script file for post-synthesis design
SIM_SYN_SCRIPT_FILE_NO_GUI = ./scripts/runscript_syn_nogui.tcl

# Preserve the synthesis transcript when a simulation target runs clean.
SYN_LOG_FILE = ./report/dc.log

# ncvlog switch 
NCVLOG_SWITCHES = \
	-STATUS \
	-MESSAGES \
	-UPDATE \
	-INCDIR $(INCLUDE_DIRECTORY)

#ncelab switches
NCELAB_SWITCHES = \
	-ACCESS +rwc \
	-NCFATAL INVSUP \
	-NCFATAL CUNOTB \
	-ERRORMAX 5 \
	-UPDATE \
	-MESSAGES \
	-TIMESCALE '1ns/10ps' \
	-LIBVERBOSE

# The supplied OSU FF models use level-qualified CLK-to-Q specify paths,
# while Design Compiler emits edge-qualified SDF paths.
NCELAB_SWITCHES_SYN = $(NCELAB_SWITCHES) -SDF_NOPATHEDGE

# ncsim simulation switches for console simulation
NCSIM_SWITCHES_NO_GUI = \
	-STATUS \
	-NOCOPYRIGHT \
	-MESSAGES \
	-NCFATAL INVSUP \
	-NOWARN DLBRLK \
	-TCL \
	-NOLOG \
	-NOKEY \
	-INPUT $(SIM_SCRIPT_FILE_NO_GUI)

# ncsim synthesis design simulation switches for console simulation
NCSIM_SWITCHES_NO_GUI_SYN = \
	-STATUS \
	-NOCOPYRIGHT \
	-MESSAGES \
	-NCFATAL INVSUP \
	-NOWARN DLBRLK \
	-TCL \
	-NOLOG \
	-NOKEY \
	-INPUT $(SIM_SYN_SCRIPT_FILE_NO_GUI)

# ncsim switches for GUI simulations
NCSIM_SWITCHES_GUI = \
	-STATUS \
	-NOCOPYRIGHT \
	-MESSAGES \
	-NCFATAL INVSUP \
	-NOWARN DLBRLK \
	-TCL \
	-NOLOG \
	-NOKEY \
	-INPUT $(SIM_SCRIPT_FILE_GUI) \
	-GUI

# ncsim systhesis design switches for GUI simulations
NCSIM_SWITCHES_GUI_SYN = \
	-STATUS \
	-NOCOPYRIGHT \
	-MESSAGES \
	-NCFATAL INVSUP \
	-NOWARN DLBRLK \
	-TCL \
	-NOLOG \
	-NOKEY \
	-INPUT $(SIM_SYN_SCRIPT_FILE_GUI) \
	-GUI


export

.PHONY: all sim simg sim_syn simg_syn syn clean dir init

all : clean elab~ sim

# analyze all the design and testbench files
ana~ : $(DESIGN_FILES)
	for f in $(DESIGN_FILES); do ncvlog $(NCVLOG_SWITCHES) -work work $$f ; done
	for f in $(TB_FILES);     do ncvlog $(NCVLOG_SWITCHES) -work work $$f ; done
	@touch ana~

ana_syn~ : $(NETLIST_FILES) $(SYN_SDF_FILE) $(TB_SYN_FILES)
	for f in $(NETLIST_FILES); do ncvlog $(NCVLOG_SWITCHES) -work work $$f ; done
	for f in $(TB_SYN_FILES); do ncvlog $(NCVLOG_SWITCHES) -work work $$f ; done
	@touch ana_syn~

$(NETLIST_FILES) $(SYN_SDF_FILE):
	@echo "Missing synthesized artifact '$@'. Run 'make syn' first." >&2
	@false

# elaborate the top module
elab~ : ana~
	ncelab $(NCELAB_SWITCHES) work.$(TOP)
	@touch elab~

elab_syn~ : ana_syn~
	ncelab $(NCELAB_SWITCHES_SYN) work.$(TOP_SYN)
	@touch elab_syn~

# run simulation without gui
sim : clean elab~
	ncsim $(NCSIM_SWITCHES_NO_GUI) work.$(TOP)

# run simulation with gui
simg : clean elab~
	ncsim $(NCSIM_SWITCHES_GUI) work.$(TOP)

sim_syn : clean elab_syn~
	ncsim $(NCSIM_SWITCHES_NO_GUI_SYN) work.$(TOP_SYN)

# run simulation with gui
simg_syn : clean elab_syn~
	ncsim $(NCSIM_SWITCHES_GUI_SYN) work.$(TOP_SYN)

syn: $(SYN_SOURCE_FILE) scripts/syn.tcl
	@mkdir -p netlist report
	dc_shell -f scripts/syn.tcl -output_log_file $(SYN_LOG_FILE)

# clean the library to have a clean start
clean :
	@rm -f ana~ ana_syn~ elab~ elab_syn~
	@rm -rf work waves.shm 
	@rm -rf ncsim*
	@rm -rf *.log
	@rm -rf .dc_work
	@rm -f default.svf
	@mkdir -p work
	@echo 'All set for a clean start'

# create directory structure
dir :
	@mkdir work
	@mkdir design
	@mkdir tb
	@mkdir include
	@mkdir scripts
	@mkdir netlist
	@mkdir report
	@echo 'Directory structure for simulation is created'

# create the basic cds.lib file
cds.lib :
	@echo 'DEFINE work work' > cds.lib

# create a blank hdl.var
hdl.var :
	@echo '# Hello Cadence' > hdl.var

init : dir cds.lib hdl.var
	@touch AUTHORS
	@echo 'Initialized the directory for simulation'
