#!/usr/bin/env bash
# ==============================================================================
# -------------------------------- FIRST SCRIPT --------------------------------
# Write script that creates the directories structure for data analysis in your
# user area in the servers Project_ibbc_yourname/
# ==============================================================================

set -u

# this can also be done by passing the ID directly from terminal using 'ID="${1:-ID}"' but since the script is used only by me
# I can already fix ID to my fc number. 
ID="68430"
BASE_DIR="${HOME}/project_ibbc_${ID}"

# Directories that have to be created 
DIRS=(
    "${BASE_DIR}"
    "${BASE_DIR}/raw_data"
    "${BASE_DIR}/trimmed_data"
    "${BASE_DIR}/qc_raw"
    "${BASE_DIR}/qc_trimmed"
    "${BASE_DIR}/multiqc_report"
    "${BASE_DIR}/logs"
    "${BASE_DIR}/results"
    "${BASE_DIR}/scripts"
)

# Before writing the logs we need to create the dir for the logs
mkdir -p "${BASE_DIR}/logs"
SETUP_LOG="${BASE_DIR}/logs/01_setup_dirs_$(date +%Y%m%d_%H%M%S).log" # it just creates the logs with the DATE so that they don't become so messy 

{
    # this just loops throught the directories that have to be created and creates them one by one printing messages that make
    # everything easier to understand
    for dir in "${DIRS[@]}"; do
        if mkdir -p "${dir}"; then
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] OK - Directory ready: ${dir}"
        else
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERRORE - impossible to create the following directory: ${dir}" >&2
            exit 1
        fi
    done
    echo "Creation completed correctly."
} | tee -a "${SETUP_LOG}"


