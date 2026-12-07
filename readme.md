# Paired-End FASTQ QC & Trimming Pipeline

A modular Bash pipeline (with Python support for tabular metric aggregation) designed to process paired-end FASTQ datasets (>100 samples) in a reproducible, portable, and log-traceable manner, allowing for re-runs with different parameters without accidental overwriting.

---

## File structure

* **`config.sh`**: centralized configuration file containing directory paths and FASTQ file suffixes (`_R1.fastq.gz`, `_R2.fastq.gz`), tag of the run (`RUN_TAG`), CONDA environment name (`QC_ENV="tools_qc"`), computational resources (`THREADS`), parameters for trimming/filtering (`QUAL_THRESHOLD`, `MIN_LEN`, `DETECT_ADAPTERS`, `EXTRA_FASTP_OPTS`) and flags like `OVERWRITE`.
* **`01_setup_dirs.sh`**: creates the initial directory structure for the project (`raw_data`, `trimmed_data`, `qc_raw`, `qc_trimmed`, `multiqc_report`, `logs`, `results`, `scripts`) and records the execution in a dated log file inside `logs/`.
* **`02_qc_and_trim.sh`**:
  * loads `config.sh` (from the arguments from the command line, `./config.sh` or `../config.sh`).
  * Prepares the specific subfolders for the current run (`RUN_TRIM_DIR`, `RUN_QC_TRIM_DIR`, `RUN_MULTIQC_DIR`).
  * Initializes Conda and activates the `tools_qc` environment before executing every command (`init_conda` e `run_qc_tool`).
  * Collects all the paired-end sampkes in `RAW_DIR`, checks for the presence of the couple `R1`/`R2` and manages the jump/the overwriting considering the flag `OVERWRITE`.
  * Sequentially executes **FastQC** on the raw files, **fastp** for trimming and filtering, **FastQC** on the cleaned files and **MultiQC** for the aggregation of the reports.
  * Calls `03_summarize_qc.sh` and saves both the general log file from the pipeline and the log for each individual sample.
* **`03_summarize_qc.sh`**: reads all the `*_fastp.json` files generated from the previous run in the current folder, extracts the main metrics through a Python script and saves them in a CSV table in `results/qc_summary_<RUN_TAG>.csv`.

The file structure is defines as in the following photo: 

<img width="500" height="300" alt="Gemini_Generated_Image_h730slh730slh730" src="https://github.com/user-attachments/assets/ca7c843c-1850-4743-a59f-c705bd660f37" />

---

## Managing re-execution (`RUN_TAG` e `OVERWRITE`)

The idea is to have the possibility to execute the scripts again changing just the parameters without losing the results from the previous runs, to do so we do:

1. **Change `RUN_TAG`** in `config.sh` (for example from `run_q20_l50` to `run_q25_l70`): the new trimmed foles, the FastQC post-trimming reports, the MultiQC report and the CSV summary are going to be saved in subdirectories and separated files identified with the new tag in `RUN_TAG`. 
2. **Managing `OVERWRITE`**:
   * `OVERWRITE=true`: executes again everything also if the files already exist.
   * `OVERWRITE=false`: skips the samples that have already been processed with that `RUN_TAG`.

---

## Usage

1. **Creating the project directories:**
   ```bash
   chmod +x 01_setup_dirs.sh 02_qc_and_trim.sh 03_summarize_qc.sh
   ./01_setup_dirs.sh
   ```
2. **Inputing the raw FASTQ files** in `raw_data/` following the pattern`<SAMPLE>_R1.fastq.gz` and `<SAMPLE>_R2.fastq.gz`.
3. **Starting the pipeline QC, trimming, MultiQC and summary:**
   ```bash
   ./02_qc_and_trim.sh ./config.sh
   ```
4. **Manually executing the CSV summary:**
   ```bash
   ./03_summarize_qc.sh ./config.sh
   ```

---

## Output and main logs

* **setup log:** `logs/01_setup_dirs_<TIMESTAMP>.log`
* **Main pipeline log:** `logs/pipeline_<RUN_TAG>_<TIMESTAMP>.log`
* **Single sample log:** `logs/<SAMPLE>_<RUN_TAG>.log`
* **Summaty metrics log:** `logs/summarize_<RUN_TAG>_<TIMESTAMP>.log`
* **MultiQC report:** `multiqc_report/<RUN_TAG>/multiqc_report_<RUN_TAG>.html`
* **CSV metrics table:** `results/qc_summary_<RUN_TAG>.csv` with columns `sample`, `run_tag`, `raw_reads`, `clean_reads`, `reads_passed_filter`, `q30_rate_after_filtering`.


   
