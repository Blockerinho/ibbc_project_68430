#!/usr/bin/env bash
# ==============================================================================
# ------------------------- 03_summarize_qc.sh --------------------------------
# It's aim is to extract the main matrics from dei fastp JSON files for all the 
# samples of a run and generate a CSV table in the results directory where 
# everyhing is annotated.
# ==============================================================================

set -u

# reused from file 02, just checks where the config file is
if [[ $# -ge 1 ]]; then
    CONFIG_FILE="$1"
elif [[ -f "./config.sh" ]]; then
    CONFIG_FILE="./config.sh"
elif [[ -f "$(dirname "$0")/../config.sh" ]]; then
    CONFIG_FILE="$(dirname "$0")/../config.sh"
else
    echo "ERRORE: File di configurazione non trovato." >&2
    exit 1
fi

# importing the source file here
# shellcheck source=/dev/null
source "${CONFIG_FILE}"

# sets the dir name for the trimmed files for the current run 
# since at every run RUN_TAG changes to identify different runs this has to be done to update the directories
# containing the trimmed files.
RUN_TRIM_DIR="${TRIM_BASE_DIR}/${RUN_TAG}"
#creates the result and log directory if they don't exists yet
mkdir -p "${RESULTS_DIR}" "${LOG_DIR}"

# this creates the .csv file where everything is going to be saved and the log file 
SUMMARY_CSV="${RESULTS_DIR}/qc_summary_${RUN_TAG}.csv"
SUMMARY_LOG="${LOG_DIR}/summarize_${RUN_TAG}_$(date +%Y%m%d_%H%M%S).log"

{
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Started extracting metrics for the run: '${RUN_TAG}'."

    # CSV headers
    echo "sample,run_tag,raw_reads,clean_reads,reads_passed_filter,q30_rate_after_filtering" > "${SUMMARY_CSV}"

    #shopt -s nullglob
    JSON_FILES=("${RUN_TRIM_DIR}"/*_fastp.json) #creates an array with all the files that have _fastp.json in their name
    #shopt -u nullglob

    
    if [[ "${#JSON_FILES[@]}" -eq 0 ]]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: No *_fastp.json file found in ${RUN_TRIM_DIR}."
        exit 0
    fi

    # to work with CSV in a clear manner we need python 
    python3 - "${RUN_TAG}" "${SUMMARY_CSV}" "${JSON_FILES[@]}" <<'PYEOF'
import json
import os
import sys

# from this we can see that the command from terminal needs to be structured as run_tag path/to/output.csv path/to/*.json
run_tag = sys.argv[1]           # takes the first argument from the command line
out_csv = sys.argv[2]           # takes the second argument from the command line
json_paths = sys.argv[3:]       # takes the third argument from the command line

rows = []                       # temporary structure were the data is save before turning it into a row of the CSV table
# the sorting is not needed but is a good habit and since is py its easy to do
for path in sorted(json_paths):
    base = os.path.basename(path)           # from the whole path extracts only the file name
    sample = base[:-len("_fastp.json")]     # this cuts the "extension" part of the file name and keeps only the name SAMPLE1_fastp.json become SAMPLE1
    try:
        with open(path, "r", encoding="utf-8") as fh:   # opening every file from json_paths as "r" which means reading only
            data = json.load(fh)                        # this loads the json files as dictionaries, it's the standard python way to analyze json 

        # this part just gets the data 
        before_reads = data.get("summary", {}).get("before_filtering", {}).get("total_reads", "NA")     # gets the total number of reads before the filtering
        after_summary = data.get("summary", {}).get("after_filtering", {})                              # gets the data after the filtering
        after_reads = after_summary.get("total_reads", "NA")                                            # number of reads after the filtering 
        q30_rate = after_summary.get("q30_rate", "NA")                                                  # from after_summary it gets the reads with quality score higher or equal to 30
        rows.append((sample, run_tag, before_reads, after_reads, after_reads, q30_rate))                # appends the data in the temporary structure before writing the row in the CSV
    except Exception as exc:                                                                            # if there is an error then append the error informations in the CSV file
        rows.append((sample, run_tag, "ERR", "ERR", "ERR", f"ERR:{exc}"))

# this just opens the CSV file and writes whatever we've put in the rows array 
with open(out_csv, "a", encoding="utf-8") as out_fh:
    for r in rows:
        out_fh.write(",".join(str(x) for x in r) + "\n")
PYEOF

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Summary saved in: ${SUMMARY_CSV}"
} | tee -a "${SUMMARY_LOG}"