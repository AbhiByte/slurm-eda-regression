# Slurm EDA regression lab

Learn how Slurm schedules RTL simulations and synthesis runs on a laptop.

## Local cluster

```text
Mac running Docker Compose
  controller
    submission shell --> slurmctld ----+--> c1 (slurmd)
                             |         +--> c2 (slurmd)
                             v
                         slurmdbd --> MariaDB
  /work shared by controller, c1 and c2
```

The default partition, `eda`, includes c1 and c2. A batch script can
read RTL and write logs under /work from either worker. The containers
share one Docker VM, so this lab can demonstrate scheduling decisions
but cannot measure the scaling of independent servers or an NFS cluster.

See SchedMD's [architecture overview](https://slurm.schedmd.com/overview.html)
and [job launch guide](https://slurm.schedmd.com/job_launch.html).

## Milestone 0 — Start the cluster

From the repo root with Docker Desktop running, use

```sh
mkdir -p jobs
docker compose up -d --build
docker compose exec -u engineer controller bash
```

In the container, run `sinfo -N -o "%N %c %T"`. Allow a few seconds
for registration. Both c1 and c2 should show two CPUs each and be idle.
Exit the shell and run `docker compose down` on the host to stop the lab.
Named volumes preserve accounting, controller state and the MUNGE key.

### First batch job

From the controller shell in `/work`, run `sbatch jobs/hello.sh`. Use the
returned job ID to read `slurm-<id>.out` once the job finishes. Our first
run printed `engineer@c1:/work`. Either worker can run the script.
The worker writes output into the shared directory, so the same file is
visible on the Mac. See [sbatch](https://slurm.schedmd.com/sbatch.html)
and [sacct](https://slurm.schedmd.com/sacct.html).

### Lab constraints

- Compose DNS resolves service names. The controller creates one random
  [MUNGE key](https://slurm.schedmd.com/authentication.html) in a shared volume.
  Each container runs its own munged. All use the same UID for engineer.
  The database password is for this local lab only. No ports are published.
- Debian 12 ships Slurm 22.05.8. Its worker probes a cgroup backend even
  with per-job enforcement off. The containers lack systemd and its D-Bus
  service. We select the legacy [v1 plugin](https://slurm.schedmd.com/cgroup.conf.html)
  to avoid v2 initialization. No job uses cgroups. This is specific to this
  version and unsuitable for isolating untrusted jobs.
- [slurm.conf](https://slurm.schedmd.com/slurm.conf.html) uses CR_CPU to
  count two CPUs per worker. Both workers see the Docker VM's full CPU
  topology, so a hardware mismatch warning is expected. Jobs can still
  use more CPU or RAM than requested. Email notifications are disabled.
- Optional PMIx plugins for MPI are omitted. The RTL jobs run independently.

## Milestone 1 — Contention, exit codes and job steps

Run these experiments from the controller shell as `engineer`.

1. Submit `sbatch jobs/sleep.sh` three times in quick succession. Each job
   reserves two CPUs for a 60-second sleep. Watch with
   [`squeue -i 1`](https://slurm.schedmd.com/squeue.html). Two jobs run and
   one waits for resources. Stop monitoring with Ctrl+C and use
   [`scancel <jobid>`](https://slurm.schedmd.com/scancel.html) on a running
   job. In our run, job 5 waited 52 seconds and started on c1 in the same
   second that job 3 was cancelled. Check `sleep-<jobid>.out` and
   `sleep-<jobid>.err` for separate output and error logs.
2. Submit `sbatch jobs/fail.sh` and `sbatch jobs/fail-strict.sh`.
   Compare `sacct -o JobID,JobName,State,ExitCode`. Both run `false`.
   The first script continues to a successful echo. The second uses
   `set -e` and exits with status 1. Slurm records the
   [batch script's exit status](https://slurm.schedmd.com/job_exit_code.html).
3. Compare `hostname` with `srun --nodes=2 --ntasks=4 hostname`.
   [`srun`](https://slurm.schedmd.com/srun.html) launches four tasks across
   both workers and waits for them. Inspect `sacct -j <jobid> -o JobID,NTasks,NodeList`
   to see one allocation and one numbered step containing all four tasks.

## Milestone 2 — Run an RTL regression with a Slurm job array

One submission tests an [8-bit ALU](rtl/alu.v) across eight reproducible
seeds. Each seed drives 12 input vectors through ADD, SUB, AND and XOR.
The [testbench](tb/alu_tb.sv) stops at the first mismatch and prints the
seed, vector, operands, expected value and actual result.

### Run all eight seeds

From `/work` in the controller shell, compile once with Icarus Verilog,
submit the array and wait for it to finish.

```bash
mkdir -p build logs
iverilog -Wall -g2012 -s alu_tb -o build/alu.vvp rtl/alu.v tb/alu_tb.sv
array_id=$(sbatch --parsable --wait jobs/sim.sh)
echo "$array_id"
sacct -X -j "$array_id" -o JobID,State,ExitCode
```

Accounting can lag behind job completion. If you see fewer than eight
individual seed records, repeat the `sacct` command after a few seconds.
Once all eight appear with final states, run the summary.

```bash
bash scripts/summarize.sh "$array_id"
```

The [batch script](jobs/sim.sh) uses `SLURM_ARRAY_TASK_ID` as the seed.
Each element requests one CPU, so up to four can run at once. Slurm
expands `%A` to the array ID and `%a` to the seed in each log filename.
See SchedMD's [job arrays](https://slurm.schedmd.com/job_array.html)
and [sbatch options](https://slurm.schedmd.com/sbatch.html).

### What the regression caught

Seed 7 exposed a bug in bit 7 of XOR. With both inputs equal to `0x8F`,
the ALU produced `0x80` because the top bit used OR. The corrected
implementation uses `a ^ b` across all eight bits.

| Run | Seeds | Passed | Failed |
| --- | --- | ---: | ---: |
| Before the fix | 0–7 | 4 | 4 |
| Retry after recompiling | 4–7 | 4 | 0 |
| Full regression after the fix | 0–7 | 8 | 0 |

To inspect seed 7, replay it with the current build, or retry only
the four previously failing seeds, use these commands. Recompile after
any RTL change. The committed design passes all 96 checks.

```bash
cat "logs/sim-${array_id}_7.out"
vvp build/alu.vvp +SEED=7
sbatch --array=4-7 jobs/sim.sh
```

The [summary script](scripts/summarize.sh) reads
[`sacct -X`](https://slurm.schedmd.com/sacct.html) to count each array
element once. It returns `0` for a pass, `1` for a finished regression
with failures and `2` for invalid input, unavailable accounting or
inconclusive results. Check the total against the submitted seed count.
If accounting omits a seed entirely, the script cannot tell whether
that seed was requested.

## Milestone 3 — Chain jobs with Slurm dependencies

From `/work` in the controller shell, run the whole pipeline with one command.

```bash
bash scripts/pipeline.sh
```

The [submission script](scripts/pipeline.sh) uses
[`sbatch --parsable`](https://slurm.schedmd.com/sbatch.html#OPT_parsable)
to capture each job ID. It submits all four stages and exits. Slurm
starts each downstream stage only after its predecessor succeeds.
For an [array dependency](https://slurm.schedmd.com/job_array.html#SECTION_JOB-DEPENDENCIES),
`afterok` requires every seed to pass.

| Stage | What runs | Successful run | Failure experiment |
| --- | --- | --- | --- |
| [Lint](jobs/lint.sh) | Icarus checks the RTL and builds the simulator | 68 passed | 79 passed |
| [Simulate](jobs/sim.sh) | Eight independent seeds | 69 passed 8/8 | 80 failed seeds 4–7 |
| [Synthesize](jobs/synth.sh) | Yosys writes `build/alu_netlist.json` | 70 completed | 81 blocked |
| [Report](jobs/report.sh) | Yosys counts cells and finds the longest logic path | 71 completed | 82 blocked |

Use the `sacct` command printed by the script to check completion. Substitute
your own array and report IDs in this example. Run one pipeline at a time
per working directory because the jobs share build files.

```bash
bash scripts/summarize.sh 69
grep -E 'Number of cells|Longest topological path' logs/report-71.out
```

The ALU used **121 generic cells**. The longest path crossed **14 logic
levels** from `b[1]` to `result[7]`. Physical area and timing estimates
require a target cell library and timing constraints.

### What happens when a seed fails?

In a separate copy of the project, we restored the XOR bug from Milestone 2.
The RTL compiled, but four simulations failed. We inspected the
[pending reasons](https://slurm.schedmd.com/job_reason_codes.html) before
cancelling the two blocked jobs.

```text
$ squeue -o "%i %j %T %R %E"
81 alu-synth  PENDING (DependencyNeverSatisfied) afterok:80_*(failed)
82 alu-report PENDING (Dependency)               afterok:81(unfulfilled)
```

Synthesis could never start because array 80 had failed. The report still
waited on synthesis, which remained pending. Neither job consumed a CPU.
Use [`scancel`](https://slurm.schedmd.com/scancel.html) with your own blocked
job IDs to clear them. After fixing the RTL, submit a fresh pipeline.
