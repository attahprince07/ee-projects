# Electrical Engineering Experiments

Hands-on learning projects spanning digital design, power electronics, and GPU computing. Each folder is self-contained with its own README, source, and instructions to reproduce the results.

- **lc3-cpu-systemverilog** - a multi-cycle LC-3 CPU implemented in SystemVerilog with self-checking testbenches (verified in Icarus Verilog; both test programs pass)
- **gate-driver-halfbridge** - an ngspice study of MOSFET gate-drive behavior: Miller plateau, switching times, and turn-on energy across a gate-resistance sweep, with plots and analysis
- **cuda-matmul** - naive vs shared-memory-tiled CUDA matrix multiplication with a benchmarking and verification harness (requires an NVIDIA GPU to run)

These are experiments built for learning, so the READMEs lean into design rationale and what each result means rather than just usage.
