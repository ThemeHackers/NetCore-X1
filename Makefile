IVERILOG  ?= iverilog
VVP       ?= vvp
VERILATOR ?= verilator
YOSYS     ?= yosys
PYTHON    ?= python3
V6B_TOOLS ?= /tmp/oss/oss-cad-suite/bin
V6B_PATH  := $(if $(strip $(V6B_TOOLS)),PATH="$(V6B_TOOLS):$$PATH" ,)
ULX3S_SEED  ?= 2
ULX3S_ALPHA ?= 0.25
RTL       := $(sort $(wildcard rtl/*.v))

.PHONY: env check-comments lint yosys synth-ecp5 pnr-ecp5 bit-ecp5 formal sim p4 verify-hdl verify clean v6b v6b-env v6b-wrap v6b-clean ulx3s-v8 ulx3s-v8-clean ulx3s-v8-soak ulx3s-v8-soak-clean

env:
	@echo "== environment check =="
	@if $(V6B_PATH) command -v $(IVERILOG) >/dev/null 2>&1; then echo "iverilog:      FOUND ($$($(V6B_PATH) $(IVERILOG) -V 2>/dev/null | sed -n '1p'))"; else echo "iverilog:      MISSING"; fi
	@if $(V6B_PATH) command -v $(VVP) >/dev/null 2>&1; then echo "vvp:           FOUND ($$($(V6B_PATH) command -v $(VVP)))"; else echo "vvp:           MISSING"; fi
	@if $(V6B_PATH) command -v $(VERILATOR) >/dev/null 2>&1; then echo "verilator:     FOUND ($$($(V6B_PATH) $(VERILATOR) --version))"; else echo "verilator:     MISSING"; fi
	@if $(V6B_PATH) command -v $(YOSYS) >/dev/null 2>&1; then echo "yosys:         FOUND ($$($(V6B_PATH) $(YOSYS) -V))"; else echo "yosys:         MISSING"; fi
	@if $(V6B_PATH) command -v yosys-smtbmc >/dev/null 2>&1; then echo "yosys-smtbmc:  FOUND ($$($(V6B_PATH) command -v yosys-smtbmc))"; else echo "yosys-smtbmc:  MISSING"; fi
	@if $(V6B_PATH) command -v z3 >/dev/null 2>&1; then echo "z3:            FOUND ($$($(V6B_PATH) z3 --version))"; else echo "z3:            MISSING"; fi
	@if $(V6B_PATH) command -v nextpnr-ecp5 >/dev/null 2>&1; then echo "nextpnr-ecp5:  FOUND ($$($(V6B_PATH) nextpnr-ecp5 --version 2>&1 | sed -n '1p'))"; else echo "nextpnr-ecp5:  MISSING"; fi
	@if $(V6B_PATH) command -v ecppack >/dev/null 2>&1; then echo "ecppack:       FOUND ($$($(V6B_PATH) command -v ecppack))"; else echo "ecppack:       MISSING"; fi
	@if command -v p4c >/dev/null 2>&1; then echo "p4c:           FOUND ($$(p4c --version))"; else echo "p4c:           MISSING"; fi
	@if command -v simple_switch >/dev/null 2>&1; then echo "simple_switch: FOUND ($$(command -v simple_switch))"; else echo "simple_switch: MISSING"; fi
	@if command -v $(PYTHON) >/dev/null 2>&1; then echo "python:        FOUND ($$($(PYTHON) --version))"; else echo "python:        MISSING"; fi
	@if command -v $(PYTHON) >/dev/null 2>&1 && $(PYTHON) -c "import scapy" >/dev/null 2>&1; then echo "scapy:         FOUND ($$($(PYTHON) -c 'import scapy; print(scapy.__version__)'))"; else echo "scapy:         MISSING"; fi

check-comments: env
	$(PYTHON) scripts/check_no_comments.py .

lint: env
	@mkdir -p build
	$(IVERILOG) -g2005 -Wall -I rtl -o build/lint.vvp $(RTL)
	@if $(V6B_PATH) command -v $(VERILATOR) >/dev/null 2>&1; then $(VERILATOR) --lint-only -Wall --top-module netcore_x1_top -Irtl $(RTL); else echo "verilator lint: SKIPPED (tool not installed)"; fi

yosys: env
	@mkdir -p build
	@if $(V6B_PATH) command -v $(YOSYS) >/dev/null 2>&1; then printf "read_verilog -Irtl $(RTL)\nhierarchy -check -top netcore_x1_top\nproc\nopt\ncheck -assert\nstat\n" > build/ys_top.ys && $(YOSYS) -s build/ys_top.ys > build/yosys_top.log 2>&1 && tail -n 35 build/yosys_top.log; else echo "yosys: SKIPPED (tool not installed)"; fi

synth-ecp5: env
	@mkdir -p build
	@if $(V6B_PATH) command -v $(YOSYS) >/dev/null 2>&1; then printf "read_verilog -Irtl $(RTL)\nsynth_ecp5 -top netcore_x1_top -json build/netcore_x1_ecp5.json\nstat\n" > build/ys_ecp5.ys && $(YOSYS) -s build/ys_ecp5.ys -l build/yosys_ecp5.log && tail -n 25 build/yosys_ecp5.log; else echo "synth-ecp5: SKIPPED (tool not installed)"; fi

pnr-ecp5: env
	@mkdir -p build
	@if $(V6B_PATH) command -v $(YOSYS) >/dev/null 2>&1 && command -v nextpnr-ecp5 >/dev/null 2>&1; then printf "read_verilog -Irtl $(RTL) fpga/ecp5_timing_wrap.v\nsynth_ecp5 -top ecp5_timing_wrap -json build/ecp5_timing_wrap.json\nstat\n" > build/ys_ecp5_wrap.ys && $(YOSYS) -s build/ys_ecp5_wrap.ys -l build/yosys_ecp5_wrap.log && $(PYTHON) scripts/merge_ecp5_lsr.py build/ecp5_timing_wrap.json build/ecp5_timing_wrap_lsr.json ecp5_timing_wrap && nextpnr-ecp5 --85k --package CABGA381 --threads 2 --seed 1 --placer-heap-alpha 0.25 --router router2 --freq 50 --timing-allow-fail --json build/ecp5_timing_wrap_lsr.json --textcfg build/ecp5_timing_wrap.config --report build/pnr_ecp5_report.json --log build/nextpnr_ecp5.log; else echo "pnr-ecp5: SKIPPED (tool not installed)"; fi

bit-ecp5: pnr-ecp5
	@if $(V6B_PATH) command -v ecppack >/dev/null 2>&1 && [ -f build/ecp5_timing_wrap.config ]; then ecppack --compress --input build/ecp5_timing_wrap.config --bit build/netcore_x1_ecp5_85f.bit && ls -lh build/netcore_x1_ecp5_85f.bit; else echo "bit-ecp5: SKIPPED (tool or config missing)"; fi

v6b-env:
	@echo "== v6b toolchain check =="
	@echo "V6B_TOOLS: $(V6B_TOOLS)"
	@if [ -n "$(strip $(V6B_TOOLS))" ] && [ ! -d "$(V6B_TOOLS)" ]; then echo "v6b toolchain dir MISSING: $(V6B_TOOLS)"; exit 1; fi
	@if $(V6B_PATH) command -v $(YOSYS) >/dev/null 2>&1; then echo "yosys:         FOUND ($$($(V6B_PATH) $(YOSYS) -V 2>/dev/null)) [$$($(V6B_PATH) command -v $(YOSYS))]"; else echo "yosys:         MISSING"; exit 1; fi
	@if $(V6B_PATH) command -v nextpnr-ecp5 >/dev/null 2>&1; then echo "nextpnr-ecp5:  FOUND ($$($(V6B_PATH) nextpnr-ecp5 --version 2>&1 | sed -n '1p')) [$$($(V6B_PATH) command -v nextpnr-ecp5)]"; else echo "nextpnr-ecp5:  MISSING"; exit 1; fi
	@if $(V6B_PATH) command -v ecppack >/dev/null 2>&1; then echo "ecppack:       FOUND ($$($(V6B_PATH) ecppack --version 2>&1 | sed -n '1p')) [$$($(V6B_PATH) command -v ecppack)]"; else echo "ecppack:       MISSING"; exit 1; fi
	@if command -v $(PYTHON) >/dev/null 2>&1; then echo "python:        FOUND ($$($(PYTHON) --version)) [$$(command -v $(PYTHON))]"; else echo "python:        MISSING"; exit 1; fi

v6b-wrap: v6b-env
	@mkdir -p build
	@printf "read_verilog -Irtl $(RTL) fpga/ecp5_timing_wrap.v\nsynth_ecp5 -top ecp5_timing_wrap -json build/ecp5_v6b_wrap.json\nstat\n" > build/ys_v6b_wrap.ys
	$(V6B_PATH) $(YOSYS) -s build/ys_v6b_wrap.ys -l build/yosys_v6b_wrap.log
	$(PYTHON) scripts/merge_ecp5_lsr.py build/ecp5_v6b_wrap.json build/ecp5_v6b_wrap_lsr.json ecp5_timing_wrap
	$(V6B_PATH) nextpnr-ecp5 --85k --package CABGA381 --threads 2 --seed 1 --placer-heap-alpha 0.25 --router router2 --freq 50 --timing-allow-fail --json build/ecp5_v6b_wrap_lsr.json --textcfg build/ecp5_v6b_wrap.config --report build/pnr_ecp5_report_v6b_s1_a25.json --log build/nextpnr_ecp5_v6b.log
	$(V6B_PATH) ecppack --compress --input build/ecp5_v6b_wrap.config --bit build/netcore_x1_v6b_ecp5_85f.bit
	@ls -lh build/netcore_x1_v6b_ecp5_85f.bit

v6b: v6b-wrap ulx3s-v8

v6b-clean:
	rm -f build/ys_v6b_wrap.ys build/yosys_v6b_wrap.log build/ecp5_v6b_wrap.json build/ecp5_v6b_wrap_lsr.json build/ecp5_v6b_wrap.config build/nextpnr_ecp5_v6b.log build/pnr_ecp5_report_v6b_s1_a25.json build/netcore_x1_v6b_ecp5_85f.bit

ulx3s-v8: v6b-env
	@mkdir -p build
	@printf "read_verilog -Irtl $(RTL) fpga/ulx3s_pll.v fpga/ulx3s_85f_top.v\nsynth_ecp5 -top ulx3s_85f_top -json build/ulx3s_v8_top.json\nstat\n" > build/ys_ulx3s_v8.ys
	$(V6B_PATH) $(YOSYS) -s build/ys_ulx3s_v8.ys -l build/yosys_ulx3s_v8.log
	$(PYTHON) scripts/merge_ecp5_lsr.py build/ulx3s_v8_top.json build/ulx3s_v8_top_lsr.json ulx3s_85f_top
	$(V6B_PATH) nextpnr-ecp5 --85k --package CABGA381 --threads 2 --seed $(ULX3S_SEED) --placer-heap-alpha $(ULX3S_ALPHA) --router router2 --freq 50 --timing-allow-fail --lpf fpga/ulx3s_85f.lpf --json build/ulx3s_v8_top_lsr.json --textcfg build/ulx3s_v8.config --report build/pnr_ulx3s_report_v8.json --log build/nextpnr_ulx3s_v8.log
	$(V6B_PATH) ecppack --compress --input build/ulx3s_v8.config --bit build/netcore_x1_v8_ulx3s_85f.bit
	@ls -lh build/netcore_x1_v8_ulx3s_85f.bit
	@grep -E "Max frequency" build/nextpnr_ulx3s_v8.log
	@if grep "Max frequency" build/nextpnr_ulx3s_v8.log | tail -2 | grep -q "FAIL"; then echo "TIMING FAIL: check build/nextpnr_ulx3s_v8.log"; exit 1; fi
	@echo "TIMING PASS"

ulx3s-v8-clean:
	rm -f build/ys_ulx3s_v8.ys build/yosys_ulx3s_v8.log build/ulx3s_v8_top.json build/ulx3s_v8_top_lsr.json build/ulx3s_v8.config build/nextpnr_ulx3s_v8.log build/pnr_ulx3s_report_v8.json build/netcore_x1_v8_ulx3s_85f.bit

ulx3s-v8-soak: v6b-env
	@mkdir -p build
	@printf "read_verilog -Irtl $(RTL) fpga/ulx3s_pll.v fpga/ulx3s_85f_soak_top.v\nsynth_ecp5 -top ulx3s_85f_soak_top -json build/ulx3s_v8_soak_top.json\nstat\n" > build/ys_ulx3s_soak_v8.ys
	$(V6B_PATH) $(YOSYS) -s build/ys_ulx3s_soak_v8.ys -l build/yosys_ulx3s_soak_v8.log
	$(PYTHON) scripts/merge_ecp5_lsr.py build/ulx3s_v8_soak_top.json build/ulx3s_v8_soak_top_lsr.json ulx3s_85f_soak_top
	$(V6B_PATH) nextpnr-ecp5 --85k --package CABGA381 --threads 2 --seed $(ULX3S_SEED) --placer-heap-alpha $(ULX3S_ALPHA) --router router2 --freq 50 --timing-allow-fail --lpf fpga/ulx3s_85f.lpf --json build/ulx3s_v8_soak_top_lsr.json --textcfg build/ulx3s_v8_soak.config --report build/pnr_ulx3s_soak_report_v8.json --log build/nextpnr_ulx3s_soak_v8.log
	$(V6B_PATH) ecppack --compress --input build/ulx3s_v8_soak.config --bit build/netcore_x1_v8_ulx3s_85f_soak.bit
	@ls -lh build/netcore_x1_v8_ulx3s_85f_soak.bit
	@grep -E "Max frequency" build/nextpnr_ulx3s_soak_v8.log
	@if grep "Max frequency" build/nextpnr_ulx3s_soak_v8.log | tail -2 | grep -q "FAIL"; then echo "TIMING FAIL: check build/nextpnr_ulx3s_soak_v8.log"; exit 1; fi
	@echo "TIMING PASS"

ulx3s-v8-soak-clean:
	rm -f build/ys_ulx3s_soak_v8.ys build/yosys_ulx3s_soak_v8.log build/ulx3s_v8_soak_top.json build/ulx3s_v8_soak_top_lsr.json build/ulx3s_v8_soak.config build/nextpnr_ulx3s_soak_v8.log build/pnr_ulx3s_soak_report_v8.json build/netcore_x1_v8_ulx3s_85f_soak.bit

formal: env
	$(PYTHON) scripts/run_formal.py

sim: env
	@mkdir -p build
	$(V6B_PATH) $(IVERILOG) -g2005 -Wall -I rtl -s tb_parser_512b    -o build/tb_parser.vvp rtl/netcore_parser_512b.v tb/tb_parser_512b.v && $(V6B_PATH) $(VVP) build/tb_parser.vvp
	$(V6B_PATH) $(IVERILOG) -g2005 -Wall -I rtl -s tb_cdc_async_fifo -o build/tb_cdc.vvp    rtl/cdc_async_fifo.v tb/tb_cdc_async_fifo.v && $(V6B_PATH) $(VVP) build/tb_cdc.vvp
	$(V6B_PATH) $(IVERILOG) -g2005 -Wall -I rtl -s tb_tcam_banked    -o build/tb_tcam.vvp   rtl/tcam_acl_lookup.v tb/tb_tcam_banked.v && $(V6B_PATH) $(VVP) build/tb_tcam.vvp
	$(V6B_PATH) $(IVERILOG) -g2005 -Wall -I rtl -s tb_stage1_acl     -o build/tb_stage1.vvp rtl/netcore_ma_stage1_acl.v tb/tb_stage1_acl.v && $(V6B_PATH) $(VVP) build/tb_stage1.vvp
	$(V6B_PATH) $(IVERILOG) -g2005 -Wall -I rtl -s tb_stage2_lpm_csum -o build/tb_stage2.vvp rtl/lpm_ipv4_lookup.v rtl/netcore_ma_stage2_lpm.v tb/tb_stage2_lpm_csum.v && $(V6B_PATH) $(VVP) build/tb_stage2.vvp
	$(V6B_PATH) $(IVERILOG) -g2005 -Wall -I rtl -s tb_netcore_x1_top -o build/tb_top.vvp    $(RTL) tb/tb_netcore_x1_top.v && $(V6B_PATH) $(VVP) build/tb_top.vvp
	$(V6B_PATH) $(IVERILOG) -g2005 -Wall -I rtl -s tb_ulx3s_85f_soak_top -o build/tb_soak.vvp $(RTL) fpga/ulx3s_85f_soak_top.v tb/tb_ulx3s_85f_soak_top.v && $(V6B_PATH) $(VVP) build/tb_soak.vvp

p4: env
	$(PYTHON) scripts/run_bmv2_check.py

verify-hdl: env lint yosys formal sim

verify: env check-comments lint yosys sim
	$(PYTHON) scripts/gen_test_vectors.py
	$(PYTHON) scripts/run_bmv2_check.py
	@echo "VERIFY DONE"

clean:
	rm -rf build
