#!/usr/bin/env bash
#SBATCH --job-name=alu-report
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --time=00:01:00
#SBATCH --output=logs/report-%j.out
#SBATCH --error=logs/report-%j.err

set -e

yosys -p '
    read_json build/alu_netlist.json
    stat
    ltp
'
