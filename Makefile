IVERILOG  ?= iverilog
VVP       ?= vvp
VERILATOR ?= verilator
YOSYS     ?= yosys
PYTHON    ?= python3
RTL       := $(sort $(wildcard rtl/*.v))

.PHONY: env check-comments lint yosys synth-ecp5 pnr-ecp5 bit-ecp5 formal sim p4 verify-hdl verify clean

env:
	@echo "== environment check =="
	@if command -v $(IVERILOG) >/dev/null 2>&1; then echo "iverilog:      FOUND ($$($(IVERILOG) -V 2>/dev/null | sed -n '1p'))"; else echo "iverilog:      MISSING"; fi
	@if command -v $(VVP) >/dev/null 2>&1; then echo "vvp:           FOUND ($$(command -v $(VVP)))"; else echo "vvp:           MISSING"; fi
	@if command -v $(VERILATOR) >/dev/null 2>&1; then echo "verilator:     FOUND ($$($(VERILATOR) --version))"; else echo "verilator:     MISSING"; fi
	@if command -v $(YOSYS) >/dev/null 2>&1; then echo "yosys:         FOUND ($$($(YOSYS) -V))"; else echo "yosys:         MISSING"; fi
	@if command -v yosys-smtbmc >/dev/null 2>&1; then echo "yosys-smtbmc:  FOUND ($$(command -v yosys-smtbmc))"; else echo "yosys-smtbmc:  MISSING"; fi
	@if command -v z3 >/dev/null 2>&1; then echo "z3:            FOUND ($$(z3 --version))"; else echo "z3:            MISSING"; fi
	@if command -v nextpnr-ecp5 >/dev/null 2>&1; then echo "nextpnr-ecp5:  FOUND ($$(nextpnr-ecp5 --version 2>&1 | sed -n '1p'))"; else echo "nextpnr-ecp5:  MISSING"; fi
	@if command -v ecppack >/dev/null 2>&1; then echo "ecppack:       FOUND ($$(command -v ecppack))"; else echo "ecppack:       MISSING"; fi
	@if command -v p4c >/dev/null 2>&1; then echo "p4c:           FOUND ($$(p4c --version))"; else echo "p4c:           MISSING"; fi
	@if command -v simple_switch >/dev/null 2>&1; then echo "simple_switch: FOUND ($$(command -v simple_switch))"; else echo "simple_switch: MISSING"; fi
	@if command -v $(PYTHON) >/dev/null 2>&1; then echo "python:        FOUND ($$($(PYTHON) --version))"; else echo "python:        MISSING"; fi
	@if command -v $(PYTHON) >/dev/null 2>&1 && $(PYTHON) -c "import scapy" >/dev/null 2>&1; then echo "scapy:         FOUND ($$($(PYTHON) -c 'import scapy; print(scapy.__version__)'))"; else echo "scapy:         MISSING"; fi

check-comments: env
	$(PYTHON) scripts/check_no_comments.py .

lint: env
	@mkdir -p build
	$(IVERILOG) -g2005 -Wall -I rtl -o build/lint.vvp $(RTL)
	@if command -v $(VERILATOR) >/dev/null 2>&1; then $(VERILATOR) --lint-only -Wall --top-module netcore_x1_top -Irtl $(RTL); else echo "verilator lint: SKIPPED (tool not installed)"; fi

yosys: env
	@mkdir -p build
	@if command -v $(YOSYS) >/dev/null 2>&1; then printf "read_verilog -Irtl $(RTL)\nhierarchy -check -top netcore_x1_top\nproc\nopt\ncheck -assert\nstat\n" > build/ys_top.ys && $(YOSYS) -s build/ys_top.ys > build/yosys_top.log 2>&1 && tail -n 35 build/yosys_top.log; else echo "yosys: SKIPPED (tool not installed)"; fi

synth-ecp5: env
	@mkdir -p build
	@if command -v $(YOSYS) >/dev/null 2>&1; then printf "read_verilog -Irtl $(RTL)\nsynth_ecp5 -top netcore_x1_top -json build/netcore_x1_ecp5.json\nstat\n" > build/ys_ecp5.ys && $(YOSYS) -s build/ys_ecp5.ys -l build/yosys_ecp5.log && tail -n 25 build/yosys_ecp5.log; else echo "synth-ecp5: SKIPPED (tool not installed)"; fi

pnr-ecp5: env
	@mkdir -p build
	@if command -v $(YOSYS) >/dev/null 2>&1 && command -v nextpnr-ecp5 >/dev/null 2>&1; then printf "read_verilog -Irtl $(RTL) fpga/ecp5_timing_wrap.v\nsynth_ecp5 -top ecp5_timing_wrap -json build/ecp5_timing_wrap.json\nstat\n" > build/ys_ecp5_wrap.ys && $(YOSYS) -s build/ys_ecp5_wrap.ys -l build/yosys_ecp5_wrap.log && $(PYTHON) scripts/merge_ecp5_lsr.py build/ecp5_timing_wrap.json build/ecp5_timing_wrap_lsr.json ecp5_timing_wrap && nextpnr-ecp5 --85k --package CABGA381 --threads 4 --parallel-refine --seed 3 --placer-heap-alpha 0.25 --router router2 --freq 50 --timing-allow-fail --json build/ecp5_timing_wrap_lsr.json --textcfg build/ecp5_timing_wrap.config --report build/pnr_ecp5_report.json --log build/nextpnr_ecp5.log; else echo "pnr-ecp5: SKIPPED (tool not installed)"; fi

bit-ecp5: pnr-ecp5
	@if command -v ecppack >/dev/null 2>&1 && [ -f build/ecp5_timing_wrap.config ]; then ecppack --compress --input build/ecp5_timing_wrap.config --bit build/netcore_x1_ecp5_85f.bit && ls -lh build/netcore_x1_ecp5_85f.bit; else echo "bit-ecp5: SKIPPED (tool or config missing)"; fi

formal: env
	$(PYTHON) scripts/run_formal.py

sim: env
	@mkdir -p build
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_parser_512b    -o build/tb_parser.vvp rtl/netcore_parser_512b.v tb/tb_parser_512b.v && $(VVP) build/tb_parser.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_cdc_async_fifo -o build/tb_cdc.vvp    rtl/cdc_async_fifo.v tb/tb_cdc_async_fifo.v && $(VVP) build/tb_cdc.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_tcam_banked    -o build/tb_tcam.vvp   rtl/tcam_acl_lookup.v tb/tb_tcam_banked.v && $(VVP) build/tb_tcam.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_stage1_acl     -o build/tb_stage1.vvp rtl/netcore_ma_stage1_acl.v tb/tb_stage1_acl.v && $(VVP) build/tb_stage1.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_stage2_lpm_csum -o build/tb_stage2.vvp rtl/lpm_ipv4_lookup.v rtl/netcore_ma_stage2_lpm.v tb/tb_stage2_lpm_csum.v && $(VVP) build/tb_stage2.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_netcore_x1_top -o build/tb_top.vvp    $(RTL) tb/tb_netcore_x1_top.v && $(VVP) build/tb_top.vvp

p4: env
	$(PYTHON) scripts/run_bmv2_check.py

verify-hdl: env lint yosys formal sim

verify: env check-comments lint yosys sim
	$(PYTHON) scripts/gen_test_vectors.py
	$(PYTHON) scripts/run_bmv2_check.py
	@echo "VERIFY DONE"

clean:
	rm -rf build
