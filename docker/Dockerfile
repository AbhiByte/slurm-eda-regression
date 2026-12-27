FROM debian:bookworm-slim
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    slurmctld slurmd slurmdbd slurm-client slurm-wlm-mysql-plugin munge iverilog yosys tini \
    && rm -rf /var/lib/apt/lists/* /etc/munge/munge.key \
    && useradd -m engineer
COPY docker/entrypoint.sh /usr/local/bin/start-node
ENTRYPOINT ["tini", "--", "bash", "/usr/local/bin/start-node"]
COPY config/ /etc/slurm/
RUN chown slurm /etc/slurm/slurmdbd.conf && chmod 600 /etc/slurm/slurmdbd.conf
# This lab runs independent serial processes and omits optional MPI support.
RUN rm -f /usr/lib/*/slurm-wlm/mpi_pmix*.so
