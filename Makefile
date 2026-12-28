IVERILOG ?= iverilog
VVP ?= vvp
YOSYS ?= yosys

RTL := alu.v control_unit.v data_memory.v ex_mem.v forwarding_unit.v \
	hazard_detection.v id_ex.v if_id.v immediate_generator.v \
	instruction_memory.v mem_wb.v register_file.v riscv_5stage.v

UNIT_TBS := tb_alu.v tb_control_unit.v tb_data_memory.v tb_ex_mem.v \
	tb_forwarding_unit.v tb_hazard_detection.v tb_id_ex.v tb_if_id.v \
	tb_immediate_generator.v tb_instruction_memory.v tb_mem_wb.v \
	tb_register_file.v

BUILD_DIR := build

.PHONY: all test pipeline-test branch-test unit-test synth clean

all: test

test: pipeline-test branch-test unit-test

pipeline-test:
	@mkdir -p $(BUILD_DIR)
	$(IVERILOG) -g2012 -s tb_riscv_5stage -o $(BUILD_DIR)/pipeline.vvp $(RTL) tb_riscv_5stage.v
	$(VVP) $(BUILD_DIR)/pipeline.vvp > $(BUILD_DIR)/pipeline.log 2>&1 || { cat $(BUILD_DIR)/pipeline.log; exit 1; }
	@cat $(BUILD_DIR)/pipeline.log
	@grep -q '^ALL PIPELINE TESTS PASSED$$' $(BUILD_DIR)/pipeline.log || { echo "Pipeline test did not report success"; exit 1; }
	@! grep -qiE 'FAIL|ERROR' $(BUILD_DIR)/pipeline.log || { echo "Pipeline test reported a failure"; exit 1; }

branch-test:
	@mkdir -p $(BUILD_DIR)
	$(IVERILOG) -g2012 -s tb_branch -o $(BUILD_DIR)/branch.vvp $(RTL) tb_branch.v
	$(VVP) $(BUILD_DIR)/branch.vvp > $(BUILD_DIR)/branch.log 2>&1 || { cat $(BUILD_DIR)/branch.log; exit 1; }
	@cat $(BUILD_DIR)/branch.log
	@grep -q '^ALL BRANCH TESTS PASSED$$' $(BUILD_DIR)/branch.log || { echo "Branch test did not report success"; exit 1; }
	@! grep -qiE 'FAIL|ERROR' $(BUILD_DIR)/branch.log || { echo "Branch test reported a failure"; exit 1; }

unit-test:
	@mkdir -p $(BUILD_DIR)
	@set -e; for tb in $(UNIT_TBS); do \
		name=$$(basename $$tb .v); \
		$(IVERILOG) -g2012 -s $$name -o $(BUILD_DIR)/$$name.vvp $(RTL) $$tb; \
		$(VVP) $(BUILD_DIR)/$$name.vvp > $(BUILD_DIR)/$$name.log; \
		if grep -qiE 'FAIL|ERROR' $(BUILD_DIR)/$$name.log; then \
			cat $(BUILD_DIR)/$$name.log; \
			echo "$$tb reported a failure"; \
			exit 1; \
		fi; \
	done
	@echo "ALL UNIT TESTBENCHES COMPLETED WITHOUT REPORTED FAILURES"

synth:
	@mkdir -p $(BUILD_DIR)
	$(YOSYS) -q -p 'read_verilog $(RTL); prep -top riscv_5stage; check -assert; write_verilog -noattr $(BUILD_DIR)/riscv_synth.v'

clean:
	rm -rf $(BUILD_DIR)
