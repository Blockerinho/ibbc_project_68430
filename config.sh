#!/usr/bin/env bash
# ==================================================================================================
# -------------------------------------- CONFIGURATION SCRIPT --------------------------------------
# This sets all the directory tree structure for the automatization, creates all the folders etc... 
# It also contains the main options for the run like the resources to use and the indication for
# the trimming/filtering. 
# At every run the options can be changed to execute with different phred score or min length etc... 
# ==================================================================================================

#just user ID and main directory of the project
ID="68430"
PROJECT_DIR="${HOME}/project_ibbc_${ID}"

# Working directories
RAW_DIR="${PROJECT_DIR}/raw_data"
TRIM_BASE_DIR="${PROJECT_DIR}/trimmed_data"
QC_RAW_DIR="${PROJECT_DIR}/qc_raw"
QC_TRIM_BASE_DIR="${PROJECT_DIR}/qc_trimmed"
MULTIQC_BASE_DIR="${PROJECT_DIR}/multiqc_report"
LOG_DIR="${PROJECT_DIR}/logs"
RESULTS_DIR="${PROJECT_DIR}/results"
SCRIPTS_DIR="${PROJECT_DIR}/scripts"

# Pattern of FASTQ files
# To use as, for example <SAMPLE>_R1.fastq.gz e <SAMPLE>_R2.fastq.gz
R1_SUFFIX="_R1.fastq.gz"
R2_SUFFIX="_R2.fastq.gz"

# Just and id for the run. Since it's scripting this script is going to be run more than one time, every time we run it to avoid overriding of files 
# it's enouth to change this tag. 
RUN_TAG="run_q20_l50"

# Conda environment containing QC/trimming tools (fastqc, fastp, multiqc)
QC_ENV="tools_qc"

# computational resources
THREADS=8
QUAL_THRESHOLD=20          	# min median quality score (Phred) for trimming/filtering 
MIN_LEN=50               	# min length of the reads after trimming
DETECT_ADAPTERS="--detect_adapter_for_pe"
EXTRA_FASTP_OPTS="--correction --cut_right"

# if true it overwrites existing files. 
OVERWRITE=true