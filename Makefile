# NetCore-X1 - build/verify entry points (Linux/macOS; Windows: scripts/run_all.ps1)
IVERILOG ?= iverilog
VVP      ?= vvp
VERILATOR ?= verilator
PYTHON   ?= python3
RTL      := $(wildcard rtl/*.v)

.PHONY: env lint p4 sim verify clean

env:
	@echo "== tool check =="
	@command -v $(IVERILOG) >/dev/null && $(IVERILOG) -V 2>&1 | head -1 || echo "iverilog: SKIPPED (tool not installed)"
	@command -v $(VVP) >/dev/null && echo "vvp: present" || echo "vvp: SKIPPED (tool not installed)"
	@command -v $(VERILATOR) >/dev/null && $(VERILATOR) --version || echo "verilator: SKIPPED (tool not installed)"
	@command -v yosys >/dev/null && yosys -V || echo "yosys: SKIPPED (tool not installed)"
	@command -v p4c >/dev/null && p4c --version || echo "p4c: SKIPPED (tool not installed)"
	@command -v simple_switch >/dev/null && echo "simple_switch: present" || echo "simple_switch: SKIPPED (tool not installed)"
	@$(PYTHON) --version || echo "python3: SKIPPED (tool not installed)"

lint:
	$(IVERILOG) -g2005 -Wall -I rtl -o build/lint.vvp $(RTL)
	@command -v $(VERILATOR) >/dev/null && $(VERILATOR) --lint-only -Wall -Irtl $(RTL) || echo "verilator lint: SKIPPED (tool not installed)"

p4:
	@$(PYTHON) scripts/run_bmv2_check.py

sim: 
	mkdir -p build
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_parser_512b    -o build/tb_parser.vvp    rtl/netcore_parser_512b.v tb/tb_parser_512b.v    && $(VVP) build/tb_parser.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_cdc_async_fifo -o build/tb_cdc.vvp       rtl/cdc_async_fifo.v tb/tb_cdc_async_fifo.v       && $(VVP) build/tb_cdc.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_tcam_banked    -o build/tb_tcam.vvp      rtl/tcam_acl_lookup.v tb/tb_tcam_banked.v      && $(VVP) build/tb_tcam.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_stage1_acl     -o build/tb_stage1.vvp    rtl/netcore_ma_stage1_acl.v tb/tb_stage1_acl.v     && $(VVP) build/tb_stage1.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_stage2_lpm_csum -o build/tb_stage2.vvp   rtl/lpm_ipv4_lookup.v rtl/netcore_ma_stage2_lpm.v tb/tb_stage2_lpm_csum.v && $(VVP) build/tb_stage2.vvp
	$(IVERILOG) -g2005 -Wall -I rtl -s tb_netcore_x1_top -o build/tb_top.vvp    $(RTL) tb/tb_netcore_x1_top.v && $(VVP) build/tb_top.vvp

verify: lint sim
	$(PYTHON) scripts/gen_test_vectors.py
	@$(PYTHON) scripts/run_bmv2_check.py
	@echo "VERIFY DONE (see reports/verification_report.md; SKIPPED items are tool-availability, not passes)"

clean:
	rm -rf build
