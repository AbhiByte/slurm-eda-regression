#!/usr/bin/env bash
set -e

if [[ $# != 1 || ! $1 =~ ^[0-9]+$ ]]; then
    echo "Usage: bash scripts/summarize.sh ARRAY_ID" >&2
    exit 2
fi

array_id=$1
total=0
passed=0
failed=0
failed_seeds=()

if ! records=$(sacct -X -n -P -j "$array_id" -o JobID,State,ExitCode); then
    echo "Could not retrieve accounting records for array $array_id" >&2
    exit 2
fi

while IFS='|' read -r job_id state exit_code; do
    [[ -n "$job_id" ]] || continue
    ((total += 1))
    # Only numbered array elements identify simulation seeds.
    [[ $job_id =~ ^${array_id}_[0-9]+$ ]] || continue
    case "$state" in
        COMPLETED)
            if [[ $exit_code == 0:0 ]]; then
                ((passed += 1))
            fi
            ;;
        FAILED)
            ((failed += 1))
            failed_seeds+=("${job_id##*_}")
            ;;
    esac
done <<< "$records"

echo "Array ID:     $array_id"
echo "Total:        $total"
echo "Passed:       $passed"
echo "Failed:       $failed"

# A partial run cannot establish a final pass rate.
if ((total == 0 || passed + failed != total)); then
    echo "Pass rate:    N/A (incomplete or missing results)"
    status=2
elif ((failed > 0)); then
    echo "Pass rate:    $((100 * passed / total))%"
    status=1
else
    echo "Pass rate:    100%"
    status=0
fi

if ((failed > 0)); then
    echo "Failed seeds: ${failed_seeds[*]}"
fi
exit "$status"
