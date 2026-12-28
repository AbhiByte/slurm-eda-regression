#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p build logs

lint_id=$(sbatch --parsable jobs/lint.sh)
echo "Lint submitted: $lint_id"

sim_id=$(sbatch --parsable --dependency="afterok:$lint_id" jobs/sim.sh)
echo "Simulation submitted: $sim_id"

# Wait for every seed in the simulation array to pass.
synth_id=$(sbatch --parsable --dependency="afterok:$sim_id" jobs/synth.sh)
echo "Synthesis submitted: $synth_id"

report_id=$(sbatch --parsable --dependency="afterok:$synth_id" jobs/report.sh)

echo
echo "Pipeline submitted successfully"
echo "Lint:       $lint_id"
echo "Simulation: $sim_id"
echo "Synthesis:  $synth_id"
echo "Report:     $report_id"
echo
echo "Monitor with:"
echo "sacct -X -j $lint_id,$sim_id,$synth_id,$report_id"
