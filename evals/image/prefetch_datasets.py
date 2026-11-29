"""Build-time helper: download every Hugging Face dataset the evals use into the image's HF cache.

Loads each lm-evaluation-harness task the same way `lm_eval` does (which fetches its dataset), so the cache holds
exactly what a run needs. Run it with HF_HOME/HF_DATASETS_CACHE pointing at the cache folder to fill.
Usage: python prefetch_datasets.py <path to lm_eval_tasks> [--offline-check]
"""
import sys
from pathlib import Path

from lm_eval.tasks import TaskManager, get_task_dict

# Every task cli/eval_cli.py and notebooks/run-*.ipynb run
TASKS = [
    "ifeval",
    "leaderboard_math_hard",
    "mmlu_generative",
    "truthfulqa_mc1_generative",
    "gsm8k_cot",
    "bbh_cot_zeroshot",
    "mgsm_chat",
    "global_mmlu_lite_generative",
]

include = Path(sys.argv[1]).resolve()
tm = TaskManager(include_path=str(include))
failed = []
for name in TASKS:
    try:
        get_task_dict([name], tm)   # building the task downloads its dataset
        print(f"OK    {name}", flush=True)
    except Exception as e:  # keep going so one failure lists everything that is wrong
        print(f"FAIL  {name}: {e!r}", flush=True)
        failed.append(name)

# IFEval's sentence splitter
import nltk
for pkg, path in (("punkt_tab", "tokenizers/punkt_tab"), ("punkt", "tokenizers/punkt")):
    try:
        nltk.data.find(path)               # already cached (e.g. the offline verification pass)
    except LookupError:
        if not nltk.download(pkg, quiet=True):
            failed.append(f"nltk:{pkg}")

if failed:
    sys.exit(f"Could not prefetch: {', '.join(failed)}")
