#!/usr/bin/env bash
# ==============================================================================
# ------------------------------------------------------------------------------
# 1. Wright one (or more) scripts that allow you to process your pair end fastq 
# samples (assume a large number greater than 100) with in a reproductible and 
# portable way to other datasets with minimal changes.
# 2. Assume that you need to rerun samples to improve parameters.
# 3. All your proceeding should be record in a log file.                        
# ==============================================================================

set -u

# Loads the config file considering all the possibilities of were it could be (default: ./config.sh o ../config.sh)
if [[ $# -ge 1 ]]; then # if the config file is given in input from bash it takes it from the command line and defines CONFIG_FILE as that one
    CONFIG_FILE="$1"
elif [[ -f "./config.sh" ]]; then # if the config file is in the same directory
    CONFIG_FILE="./config.sh"
elif [[ -f "$(dirname "$0")/../config.sh" ]]; then # if the config file is saved in another directory 
    CONFIG_FILE="$(dirname "$0")/../config.sh"
else
    echo "ERROR: config file not found" >&2 # if the config file cannot be find 
    exit 1
fi

# just imports the config file
source "${CONFIG_FILE}"

# defines the directories neeeded for the run 
# Here RUN_TAG is used so that at every run the files are organized in the following manner: 
#       run q20_l50 -> TRIM_BASE_DIR_run_q20_l50 -> run with phred score 20 and length 50
#       run q25_l70 -> TRIM_BASE_DIR_run_q25_l70 -> run with phred score 25 and length 70
RUN_TRIM_DIR="${TRIM_BASE_DIR}/${RUN_TAG}" # here all the trimmed reads will end up
RUN_QC_TRIM_DIR="${QC_TRIM_BASE_DIR}/${RUN_TAG}" # all the FASTQC reports will end up here
RUN_MULTIQC_DIR="${MULTIQC_BASE_DIR}/${RUN_TAG}" # all the MULTIQC reports will end up here

# creates all the above directories in one step if they don't exist already 
mkdir -p "${RUN_TRIM_DIR}" "${RUN_QC_TRIM_DIR}" "${RUN_MULTIQC_DIR}" "${LOG_DIR}" "${RESULTS_DIR}"

# -- All your proceeding should be record in a log file. -- 

TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
MAIN_LOG="${LOG_DIR}/pipeline_${RUN_TAG}_${TIMESTAMP}.log"

# @helper: writes on terminal and log file with timestamp
log_msg() {
    local level="$1" #takes the first argument of the function, usually "INFO" 
    shift
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [${level}] $*" | tee -a "${MAIN_LOG}" 
    # this one prints on the terminal the following structure Date-first argument given in input-everything 
    # else passed in input and saves it also in the log file.
}

# The following code is important because all the QC tools are installed inside of a conda envinroment that has to be activated 
# Inizializes CONDA 
init_conda() {
    if ! command -v conda >/dev/null 2>&1; then
        log_msg "ERROR" "Conda command not found in the PATH."
        return 1
    fi
    eval "$(conda shell.bash hook)"
    CONDA_INITIALIZED=1
}

# Activates 'tools_qc' environment
run_qc_tool() {
    local tool="$1"
    shift

    if [[ "${CONDA_INITIALIZED:-0}" -eq 0 ]]; then
        init_conda || return 1
    fi

    conda activate "${QC_ENV}" >/dev/null 2>&1 || {
        log_msg "ERROR" "Impossible to start Conda environment'${QC_ENV}'."
        return 1
    }

    "${tool}" "$@"
}

# the following commands write in the log using the helper defined above
log_msg "INFO" "=================================================================="
log_msg "INFO" "Started pipeline paired-end QC & Trimming"
log_msg "INFO" "Config file:     ${CONFIG_FILE}"
log_msg "INFO" "RUN_TAG:         ${RUN_TAG}"
log_msg "INFO" "RAW_DIR:         ${RAW_DIR}"
log_msg "INFO" "TRIM_DIR:        ${RUN_TRIM_DIR}"
log_msg "INFO" "THREADS:         ${THREADS}"
log_msg "INFO" "QUAL_THRESHOLD:  ${QUAL_THRESHOLD}"
log_msg "INFO" "MIN_LEN:         ${MIN_LEN}"
log_msg "INFO" "OVERWRITE:       ${OVERWRITE}"
log_msg "INFO" "=================================================================="

# Collects all the files R1 in the raw_data folder
shopt -s nullglob
R1_FILES=("${RAW_DIR}"/*"${R1_SUFFIX}")
shopt -u nullglob

TOTAL_SAMPLES="${#R1_FILES[@]}"
if [[ "${TOTAL_SAMPLES}" -eq 0 ]]; then
    log_msg "ERROR" "No file found with pattern'${RAW_DIR}/*${R1_SUFFIX}'."
    exit 1
fi

log_msg "INFO" "Found ${TOTAL_SAMPLES} samples to process."

SUCCESS_COUNT=0
SKIP_COUNT=0
FAIL_COUNT=0

# Loops on each paired-end sample (generally is going to loop 2 times for each sample one for R1 and one for R2)
for r1_path in "${R1_FILES[@]}"; do
    r1_filename="$(basename "${r1_path}")"
    sample_name="${r1_filename%"${R1_SUFFIX}"}"
    r2_path="${RAW_DIR}/${sample_name}${R2_SUFFIX}"

    # Checks if the corresponding R2 files exists
    if [[ ! -f "${r2_path}" ]]; then
        log_msg "ERROR" "Sample ${sample_name}: File R2 missing (${r2_path}). Skipping..."
        FAIL_COUNT=$((FAIL_COUNT + 1))
        continue
    fi

    out_r1="${RUN_TRIM_DIR}/${sample_name}_trimmed${R1_SUFFIX}"
    out_r2="${RUN_TRIM_DIR}/${sample_name}_trimmed${R2_SUFFIX}"
    fastp_json="${RUN_TRIM_DIR}/${sample_name}_fastp.json"
    fastp_html="${RUN_TRIM_DIR}/${sample_name}_fastp.html"
    sample_log="${LOG_DIR}/${sample_name}_${RUN_TAG}.log"

    # Gestione riesecuzione / salto campioni già completati
    if [[ -f "${out_r1}" && -f "${out_r2}" && "${OVERWRITE}" != "true" ]]; then
        log_msg "INFO" "Sample ${sample_name}: output already existing and OVERWRITE=false. Skipping." # this actually depends hardly on OVERWRITE defined in config.sh 
        # if OVERWRITE=true this is never going to get triggered 
        SKIP_COUNT=$((SKIP_COUNT + 1))
        continue
    fi

    log_msg "INFO" "Starting to analyze the sample: ${sample_name}"

    {
        echo "=== Sample: ${sample_name} | RUN_TAG: ${RUN_TAG} | $(date) ==="

        # 1. FastQC on raw files
        r1_prefix="${r1_filename%.fastq.gz}"
        r2_base="$(basename "${r2_path}")"
        r2_prefix="${r2_base%.fastq.gz}"

        if [[ "${OVERWRITE}" == "true" || ! -f "${QC_RAW_DIR}/${r1_prefix}_fastqc.html" ]]; then
            echo "[FastQC RAW] ${sample_name}"
            run_qc_tool fastqc -t "${THREADS}" -o "${QC_RAW_DIR}" "${r1_path}" "${r2_path}"
        else
            echo "[FastQC RAW] already existing for ${sample_name}. Skipping."
        fi

        # 2. Trimming and cleaning with fastp
        echo "[fastp] ${sample_name} (q=${QUAL_THRESHOLD}, length_required=${MIN_LEN})"
        # shellcheck disable=SC2086 -> this is just the bash command used in class 
        run_qc_tool fastp \
            -i "${r1_path}" \
            -I "${r2_path}" \
            -o "${out_r1}" \
            -O "${out_r2}" \
            --qualified_quality_phred "${QUAL_THRESHOLD}" \
            --length_required "${MIN_LEN}" \
            --thread "${THREADS}" \
            ${DETECT_ADAPTERS} \
            ${EXTRA_FASTP_OPTS} \
            --json "${fastp_json}" \
            --html "${fastp_html}"

        # 3. FastQC on the trimmed files
        out_r1_base="$(basename "${out_r1}")"
        out_r2_base="$(basename "${out_r2}")"
        out_r1_prefix="${out_r1_base%.fastq.gz}"
        out_r2_prefix="${out_r2_base%.fastq.gz}"

        echo "[FastQC TRIMMED] ${sample_name}"
        run_qc_tool fastqc -t "${THREADS}" -o "${RUN_QC_TRIM_DIR}" "${out_r1}" "${out_r2}"

    } >> "${sample_log}" 2>&1

    EXIT_CODE=$?
    if [[ "${EXIT_CODE}" -eq 0 ]]; then
        log_msg "INFO" "Finished with success: ${sample_name} (log: ${sample_log})"
        SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
    else
        log_msg "ERROR" "Error (exit code ${EXIT_CODE}) on the sample: ${sample_name}. Details in the log."
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done

# 4. MultiQC on raw QC, QC trimmed and report JSON from fastp
log_msg "INFO" "Starting MultiQC for aggregation of the report from the run: '${RUN_TAG}'..."
if run_qc_tool multiqc \
    "${QC_RAW_DIR}" \
    "${RUN_QC_TRIM_DIR}" \
    "${RUN_TRIM_DIR}" \
    -o "${RUN_MULTIQC_DIR}" \
    --filename "multiqc_report_${RUN_TAG}.html" \
    --force >> "${MAIN_LOG}" 2>&1; then
    log_msg "INFO" "Report MultiQC saved in: ${RUN_MULTIQC_DIR}/multiqc_report_${RUN_TAG}.html"
else
    log_msg "ERROR" "MultiQC error. Check the log."
fi

# 5. Integrates the third script to generate all the metrics in an automatic way
SUMMARY_SCRIPT="${SCRIPTS_DIR}/03_summarize_qc.sh"
if [[ -x "${SUMMARY_SCRIPT}" ]]; then
    log_msg "INFO" "Executing summary script: ${SUMMARY_SCRIPT}"
    "${SUMMARY_SCRIPT}" "${CONFIG_FILE}" >> "${MAIN_LOG}" 2>&1 || \
        log_msg "WARN" "Summary scipt has encountered an error. Check the log."
fi

log_msg "INFO" "=================================================================="
log_msg "INFO" "Summary of the run '${RUN_TAG}': Total=${TOTAL_SAMPLES} | OK=${SUCCESS_COUNT} | Skipped=${SKIP_COUNT} | Errors=${FAIL_COUNT}"
log_msg "INFO" "=================================================================="

# gives error if even one of the sample files fails the run
if [[ "${FAIL_COUNT}" -gt 0 ]]; then
    exit 1
fi
exit 0