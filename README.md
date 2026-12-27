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
