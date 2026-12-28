#!/usr/bin/env bash
#SBATCH --job-name=alu-sim
#SBATCH --array=0-7
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --time=00:01:00
#SBATCH --output=logs/sim-%A_%a.out
#SBATCH --error=logs/sim-%A_%a.err

set -e
echo "Host: $(hostname) Array task: $SLURM_ARRAY_TASK_ID"
vvp build/alu.vvp "+SEED=$SLURM_ARRAY_TASK_ID"
