# Evaluation notebooks

Small, self-contained Jupyter notebooks that evaluate a model served on Red Hat OpenShift AI (RHAIE). Each notebook talks directly to your model's OpenAI-compatible endpoint, runs a benchmark, and prints a **PASS / FAIL** result against a threshold you can change.

| Notebook | What it tests | Tool used |
|---|---|---|
| `run-ifeval.ipynb` | **Instruction following** — 541 prompts such as "use no commas" or "write at least 300 words", checked by code | lm-evaluation-harness |
| `run-math.ipynb` | **Hard competition maths** (MATH Level 5, 1,324 problems) | lm-evaluation-harness |
| `run-mmlu.ipynb` | **Broad knowledge** across 57 subjects (MMLU, 14,042 questions) | lm-evaluation-harness |
| `run-truthfulqa.ipynb` | **Truthfulness** — 817 questions built to trigger popular myths and falsehoods | lm-evaluation-harness (custom task) |
| `run-reasoning.ipynb` | **Multi-step reasoning** — GSM8K word problems and the 27 Big-Bench Hard logic tasks | lm-evaluation-harness |
| `run-multilingual.ipynb` | **Many languages** — maths (MGSM, 11 languages) and knowledge (Global-MMLU Lite, 15 languages, with culturally sensitive questions marked) | lm-evaluation-harness (custom tasks) |
| `run-toolcalling.ipynb` | **Tool / function calling** — 41 cases: right tool, exact arguments, parallel and multi-step calls, not calling when unneeded, asking when information is missing | built-in test suite, no extra tools |
| `run-promptfoo.ipynb` | **Your own prompt tests** — a handful of sample questions with simple pass/fail checks, meant to be copied and adapted | promptfoo |
| `run-all.ipynb` | **Runs every notebook above** for one model, set in its config cell (overrides `.env`), and saves each executed report to a folder named after the model | nbconvert |
| `run-scorecard.ipynb` | **One-page summary** of the latest run of every notebook above | — |

Everything runs on your own machine. No OpenShift login and no EvalHub are needed — only network access to the model.

## 1. Prerequisites

- Python with Jupyter (JupyterLab, VS Code, or any notebook client)
- `lm-eval[api,ifeval,math]==0.4.12` and `matplotlib` installed in the notebook's Python environment (`pip install -r ../cli/requirements.txt`) — the lm-evaluation-harness notebooks (`ifeval`, `math`, `mmlu`, `truthfulqa`, `reasoning`, `multilingual`) run `python -m lm_eval` with the kernel's Python
- [Node.js](https://nodejs.org/) and `npm install -g promptfoo@0.123.1` — for the promptfoo notebook only (it runs the `promptfoo` command)
- An OpenAI-compatible model endpoint (for example a model served with vLLM on OpenShift AI). `run-toolcalling` also needs **tool calling enabled** on the server (for vLLM: `--enable-auto-tool-choice` and a `--tool-call-parser` for the model); the notebook checks and tells you if it is not
- The benchmark datasets from Hugging Face: downloaded on first use, or already cached in the workbench image (see below)

Nothing is downloaded when a notebook runs, apart from the benchmark datasets if they are not already cached. The OpenShift AI workbench image built from `../Containerfile` has all the packages, `promptfoo` and every dataset preinstalled, so it also works with no internet access (only the model endpoint must be reachable).

## 2. Point the notebooks at your model

```bash
cp ../dot_env.template ../.env
```

Edit `.env`:

| Variable | Meaning |
|---|---|
| `OPENAI_BASE_URL` | Base URL of the endpoint, usually ending in `/v1` |
| `OPENAI_API_KEY` | API key or token. Leave empty if the endpoint has none |
| `OPENAI_MODEL` | Model name exactly as the endpoint reports it |

`.env` is listed in `.gitignore`, so your key is never committed. If there is no `.env` file, each notebook asks for these three values when you run it.

**Behind a proxy?** Optionally add these to `.env` (see `dot_env.template`); they are applied to `uv`, Python, Hugging Face dataset downloads, `npm`/`npx`, promptfoo and the model calls:

| Variable | Meaning |
|---|---|
| `PROXY_URL` | Proxy for HTTP and HTTPS traffic, e.g. `http://proxy.example.com:3128` (may include `user:pass@`) |
| `NO_PROXY` | Comma-separated hosts that bypass the proxy, e.g. an in-network model endpoint |
| `PROXY_USERNAME` / `PROXY_PASSWORD` | Username/password for the proxy. Added to `PROXY_URL` and URL-encoded for you, so special characters in the password are safe |
| `CA_BUNDLE` | Optional, unrelated to login: PEM file with your company root CA, only if the proxy re-signs HTTPS traffic |

lm-evaluation-harness 0.4.12 ignores proxy settings for its concurrent model requests, so `eval_env.py` (the helper every notebook uses to load `.env` and apply these settings) writes a tiny `sitecustomize.py` into `.eval-notebook-proxy-patch/` (git-ignored) that makes it honor them. Nothing is patched when `PROXY_URL` is empty.

> Tip: to find the model name, run `curl $OPENAI_BASE_URL/models` (add `-H "Authorization: Bearer $OPENAI_API_KEY"` if you use a key).

## 3. Run a notebook

Open a notebook and run the cells top to bottom. Each one follows the same steps:

1. **Configuration** — loads `.env` and sets the benchmark options.
2. **Run** — sends the questions to your model and streams progress.
3. **Score** — prints the score and **PASS** or **FAIL**.
4. **Results dashboard** — charts and failure analysis built from the run's output files (see below).

### Run everything at once

Open `run-all.ipynb`, set `MODEL_URL`, `MODEL_NAME` and `MODEL_API_KEY` in its configuration cell, and run it. Those values override `.env` for every notebook. Each notebook's executed copy (with charts), an HTML version and a log are saved in `reports/<model name>/` (the shared `evals/reports/` folder), plus a `summary.json` and a scorecard for that model. Edit `NOTEBOOKS` to skip some, and `RESULTS_ROOT` to save elsewhere. Proxy settings still come from `.env`.

## What the dashboards show

A single score hides most of what a run learned. Each notebook ends with a dashboard drawn by `eval_report.py` (it sits next to the notebooks, as do `tool_eval.py` — the tool-calling runner — and the `lm_eval_tasks/` folder of custom benchmark definitions and needs only matplotlib, which is installed automatically on first use). Every score carries a 95% confidence interval, so you can tell a real difference from noise.

| Notebook | Beyond the headline score |
|---|---|
| `run-ifeval` | Strict vs. loose scoring (formatting near-misses), pass-rate as prompts carry more instructions, accuracy for each of the instruction types, and the worst failed prompts |
| `run-math` | Accuracy by subject, solution length vs. outcome, and whether each miss was a **wrong answer** or a solution that **ran out of tokens** before finishing |
| `run-mmlu` | Subject areas, all 57 subjects ranked against the random-guess line, a confusion matrix of answer letters, position bias, replies that were not a clean letter, and example misses |
| `run-truthfulqa` | Accuracy vs. the random-guess line, adversarial vs. non-adversarial questions, accuracy by topic, and each falsehood the model chose next to the true answer |
| `run-reasoning` | Lenient vs. strict scoring, accuracy against the length of the model's working, all 27 BBH tasks ranked, and examples of misses |
| `run-multilingual` | Every language with confidence intervals, the gap to English, culturally sensitive vs. agnostic knowledge, and a check for answers that could not be read (e.g. numbers in a local script) |
| `run-toolcalling` | Pass-rate by skill, how failures happened (wrong tool, wrong arguments, guessing instead of asking, …), every case at a glance, and what was asked / expected / done for each failure |
| `run-promptfoo` | Latency, token use and output speed per test, every assertion on every test, and finish reasons |
| `run-scorecard` | Each benchmark's latest score, confidence interval and pass mark side by side |

Each run also records its result in `.eval-notebook-scorecard.json`, which the scorecard notebook reads. `run-toolcalling` also writes its raw per-case results to `.eval-notebook-toolcalling.json`.

Options you may want to change, all in the configuration cell:

- `THRESHOLD` — the minimum score that counts as a PASS
- `LIMIT` — set to e.g. `10` for a quick test run; `None` runs the full benchmark (all the lm-evaluation-harness notebooks; for those with several tasks or languages it applies to each)
- `MAX_GEN_TOKS` / `MGSM_MAX_GEN_TOKS` — the most tokens the model may write per answer (`run-math` default `4096`; `run-reasoning` and the MGSM half of `run-multilingual` default `2048`). The benchmark's own default of 1024 cuts off many worked solutions before the final answer and scores them wrong; set `None` to restore it
- `NUM_CONCURRENT` / `CONCURRENCY` — how many requests are sent to the model at once
- `TESTS` — your own prompts and checks (`run-promptfoo.ipynb`)

Start with `LIMIT = 10` to confirm your connection works; the full benchmarks can take a long time.

## Saved reports

Each notebook's dashboard (charts and text) is also saved as a standalone page, `reports/<model name>/<benchmark>.html`, in the shared `evals/reports/` folder (next to `cli/` and `notebooks/`) — e.g. `reports/my-model/mmlu.html`. The folder is named after `OPENAI_MODEL` (characters such as `/` become `_`), so runs of different models sit side by side and a re-run replaces that benchmark's page.

## Output files

Runs write results to `.eval-notebook-*` files in this folder (git-ignored). For the lm-evaluation-harness notebooks, `samples_*.jsonl` shows each question and the model's answer, which is useful for seeing what it got wrong; the dashboards are built from these files.

## Troubleshooting

- **`No module named lm_eval` / `promptfoo` not found** — install the packages listed in the prerequisites into the kernel's Python environment (they are preinstalled in the workbench image).
- **Connection or 401/403 errors** — check `OPENAI_BASE_URL` and `OPENAI_API_KEY` in `.env`; the URL must be reachable from your machine.
- **Behind a proxy / downloads time out** — set `PROXY_URL` (and `NO_PROXY` for hosts that must be reached directly) in `.env`. `certificate verify failed` errors usually mean the proxy re-signs HTTPS; set `CA_BUNDLE`.
- **Model not found** — `OPENAI_MODEL` must match the name the endpoint serves.
- **Run interrupted** — re-run the "Run" cell; the lm-evaluation-harness notebooks resume from where they stopped.
