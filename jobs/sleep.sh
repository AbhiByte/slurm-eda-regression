#!/usr/bin/env bash
#SBATCH --job-name=sleep
#SBATCH --ntasks=1
#SBATCH --nodes=1
#SBATCH --cpus-per-task=2
#SBATCH --time=00:02:00
#SBATCH --output=sleep-%j.out
#SBATCH --error=sleep-%j.err

set -e
echo "CPUs per task: $SLURM_CPUS_PER_TASK"
echo "Job $SLURM_JOB_ID started on $(hostname) at $(date)"
sleep 60
echo "Job $SLURM_JOB_ID finished at $(date)"
