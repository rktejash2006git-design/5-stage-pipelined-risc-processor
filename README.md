# 5-Stage Pipelined RISC Processor

An educational 32-bit RISC-V (RV32I subset) processor implemented in Verilog. This repository is a reconstructed implementation, not a recovered copy of the original project.

## Architecture

```mermaid
flowchart LR
 IF[Instruction Fetch] --> ID[Instruction Decode]
 ID --> EX[Execute]
 EX --> MEM[Memory Access]
 MEM --> WB[Write Back]
 WB -. Register writeback .-> ID
 EX -. Branch redirect .-> IF
 MEM -. Forwarding .-> EX
 WB -. Forwarding .-> EX
```

- Five stages with IF/ID, ID/EX, EX/MEM and MEM/WB pipeline registers.
- 32 general-purpose registers with hardwired x0.
- Separate 256-word instruction and data memories.
- EX/MEM and MEM/WB forwarding, one-cycle load-use interlock, and control-hazard flushing on taken branches and jumps.
- Supported instructions: ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND; corresponding immediate operations; LW, SW; BEQ, BNE, BLT, BGE, BLTU, BGEU; LUI, AUIPC, JAL, JALR.

## Files

- `rtl/risc_core.v`: processor RTL
- `tb/tb_risc_core.v`: self-checking directed simulation
- `Makefile`: Icarus Verilog simulation commands

## Run the simulation

With Icarus Verilog installed:

```sh
make test
```

Or in Vivado, add the RTL as a design source, the testbench as a simulation source, set `tb_risc_core` as simulation top, and run behavioral simulation. In ModelSim, compile both files and simulate `tb_risc_core`.

The testbench initializes memory, checks register and memory results, and generates `pipeline.vcd`. A successful run prints `PASS: all directed checks`.

## Verification scope and limitations

The directed testbench covers arithmetic, forwarding, load-use stalling, load/store, taken and untaken branches, jump link and flushing, and x0 behavior. It does not exhaustively verify every supported instruction. This is a teaching core, not a complete compliant RV32I implementation: no byte/halfword accesses, exceptions, interrupts, CSRs, external bus or instruction loader. Invalid instructions have no intended architectural side effects; out-of-range or misaligned word accesses are not trapped. Memory is initialized through the testbench; FPGA integration requires a suitable memory initialization/loading interface. No timing, area, power or FPGA implementation results are claimed.

## Author

RK Tejash — ECE undergraduate, SRM IST

## GitHub Actions

[![Verilog Simulation](https://github.com/rktejash2006git-design/5-stage-pipelined-risc-processor/actions/workflows/simulation.yml/badge.svg)](https://github.com/rktejash2006git-design/5-stage-pipelined-risc-processor/actions/workflows/simulation.yml)

The workflow installs Icarus Verilog on a hosted Ubuntu runner and runs the self-checking testbench on pushes and pull requests. It can also be triggered manually. Download the `risc-simulation` artifact for the log and VCD waveform when generated. A passing run verifies only the included directed checks.
