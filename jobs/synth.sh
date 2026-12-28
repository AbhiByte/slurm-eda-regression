#!/usr/bin/env bash
#SBATCH --job-name=alu-synth
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --time=00:01:00
#SBATCH --output=logs/synth-%j.out
#SBATCH --error=logs/synth-%j.err

set -e

yosys -p '
    read_verilog rtl/alu.v
    synth -top alu
    write_json build/alu_netlist.json
'
