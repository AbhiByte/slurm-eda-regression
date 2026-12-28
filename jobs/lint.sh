#!/usr/bin/env bash
#SBATCH --job-name=alu-lint
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --time=00:01:00
#SBATCH --output=logs/lint-%j.out
#SBATCH --error=logs/lint-%j.err

set -e

# Check the RTL before rebuilding the simulation.
iverilog -g2012 -Wall -tnull -s alu rtl/alu.v
iverilog -g2012 -Wall -s alu_tb -o build/alu.vvp rtl/alu.v tb/alu_tb.sv
