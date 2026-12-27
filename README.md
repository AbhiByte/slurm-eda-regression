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
