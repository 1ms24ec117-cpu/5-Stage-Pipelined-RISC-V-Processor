# Design, Simulation and Verification of a 5-Stage Pipelined RISC-V Processor

## Project Overview
This project implements a 5-stage pipelined RISC-V processor using Verilog HDL.

The processor is based on the RV32I instruction subset and demonstrates instruction execution through five pipeline stages.

## Pipeline Architecture
1. Instruction Fetch (IF)
2. Instruction Decode (ID)
3. Execute (EX)
4. Memory Access (MEM)
5. Write Back (WB)

## Supported Instructions
- ADD
- SUB
- AND
- OR
- ADDI
- LW
- SW
- BEQ

## Key Features
- Five-stage pipelined architecture
- Pipeline registers
- Data forwarding
- Hazard detection
- Load-use stall handling
- Branch handling and pipeline flushing
- Register x0 protection

## Tools Used
- Verilog HDL
- EDA Playground
- Icarus Verilog
- EPWave (waveform verification)

## Verification
The processor was tested using individual module testbenches and integrated pipeline testbenches.

The final ALU integration test achieved 7 PASS and 0 FAIL. Separate tests were conducted for branching, forwarding, load-use hazards, memory operations and register protection.

## Repository Structure
- RTL: Verilog design modules
- Testbench: Individual and integrated testbenches
- Simulation_Results: Simulation outputs and waveforms
- Documentation: Project report and presentation

## Project Status
RTL implementation and functional simulation testing completed for the implemented instruction subset. Waveform evidence and documentation are being organized.

## Author
ECE Student
