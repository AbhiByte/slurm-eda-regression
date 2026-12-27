#!/bin/bash
set -eu

# Compose starts the controller first. Only it initializes the shared key.
install -d -o munge -g munge -m 0700 /etc/munge /var/log/munge
install -d -o munge -g munge -m 0755 /run/munge
if [[ $HOSTNAME == controller && ! -s /etc/munge/munge.key ]]; then
    install -o munge -g munge -m 0400 /dev/null /etc/munge/munge.key
    head -c 1024 /dev/urandom > /etc/munge/munge.key
fi
runuser -u munge -- munged

if [[ $HOSTNAME == controller ]]; then
    install -d -o slurm -g slurm /var/lib/slurm
    slurmdbd -D &
    for attempt in {1..30}; do
        if getent hosts c1 c2 >/dev/null && sacctmgr -n show cluster >/dev/null 2>&1; then
            exec slurmctld -D
        fi
        sleep 1
    done
    echo "Check Docker DNS and accounting daemon readiness" >&2
    exit 1
fi

mkdir -p /var/spool/slurmd
exec slurmd -D
