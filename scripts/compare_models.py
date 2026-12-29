"""Asks one local GGUF model every prompt and writes a Markdown report.

Usage: compare_models.py LLAMA_SERVER MODEL.gguf PROMPTS.txt REPORT.md NAME
Uses llama-server so that each model gets its own official chat format.
"""
import json
import subprocess
import sys
import time
import urllib.request

server, model, prompts, report, name = sys.argv[1:6]
BASE = "http://127.0.0.1:8099"


def call(path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(BASE + path, data, {"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=600) as response:
        return json.load(response)


with open("server.log", "w") as log:
    process = subprocess.Popen(
        [server, "-m", model, "--jinja", "-c", "2048", "-np", "1", "-t", "4",
         "--port", "8099"], stdout=log, stderr=log)
try:
    for _ in range(180):
        try:
            call("/health")
            break
        except Exception:
            if process.poll() is not None:
                sys.exit("llama-server stopped:\n" + open("server.log").read()[-3000:])
            time.sleep(1)
    else:
        sys.exit("llama-server did not become ready.")

    kwargs = {"chat_template_kwargs": {"enable_thinking": False}}
    sample = [{"role": "user", "content": "Q1"}, {"role": "assistant", "content": "A1"},
              {"role": "user", "content": "Q2"}]
    lines = [f"## {name}", "", "Chat format: `" +
             json.dumps(call("/apply-template", {"messages": sample, **kwargs})["prompt"]) + "`", ""]
    with open(prompts, encoding="utf-8") as handle:
        for prompt in (line.strip() for line in handle):
            if not prompt or prompt.startswith("#"):
                continue
            result = call("/v1/chat/completions", {
                "messages": [{"role": "user", "content": prompt}],
                "max_tokens": 256, "temperature": 0.3, "top_p": 0.9, "seed": 1, **kwargs})
            timing = result.get("timings", {})
            lines += [f"**{prompt}**", "", result["choices"][0]["message"].get("content") or "(empty)", "",
                      f"_{timing.get('prompt_n')} prompt tokens, {timing.get('predicted_n')} reply tokens, "
                      f"{timing.get('predicted_per_second', 0):.1f} tokens/s_", ""]
    with open(f"/proc/{process.pid}/status") as status:
        lines.append("Peak memory: " + next(l for l in status if l.startswith("VmHWM")).split(":")[1].strip())
    text = "\n".join(lines) + "\n"
    with open(report, "w", encoding="utf-8") as output:
        output.write(text)
    print(text)
finally:
    process.terminate()
