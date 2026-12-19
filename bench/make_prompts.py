"""Rebuild the benchmark inputs from a llama.cpp source tree (commit e3473aa5c).

Both inputs are made only of public llama.cpp files, so they are not stored in this repo:
  req_l8.json   the ~78k-token "agent step" request (docs as background + a code-editing task)
  ppl_text.txt  the perplexity text (docs/build.md + README.md)

usage:
  git clone https://github.com/ggml-org/llama.cpp && git -C llama.cpp checkout e3473aa5c
  python make_prompts.py llama.cpp prompts
The script prints sha256 of each file and whether it matches the published runs.
"""
import hashlib, json, pathlib, sys

DOCS_CHARS = 254247
EXPECTED = {
    "req_l8.json": "628f1bee9b03694c231b2df1402b85a22f0b3eb03cf20610b50f2328808fe1ef",  # sha256
    "ppl_text.txt": "5cadb91d7d9fe76b47b34325aea772dc9b52523c376a2326e0c272cec12b4080",  # sha256
}
TASK = ("\n\nReference material above is background only. Now the actual task: below is a Python file. "
        "Add a log.debug(...) call at the start of every function and method (logging the function name and its key "
        "arguments), add \"import logging\" and \"log = logging.getLogger(__name__)\" if missing, and change nothing else. "
        "Output the complete modified file in one python code block.\n\n### FILE TO MODIFY: gguf_new_metadata.py\n```python\n")


def req_l8(root: pathlib.Path) -> bytes:
    files = sorted((root / "docs").rglob("*.md"), key=lambda p: p.relative_to(root).as_posix().lower())
    docs = "# Reference material (llama.cpp documentation)\n\n" + "".join(
        f"### FILE: {p.relative_to(root).as_posix()}\n{p.read_text(encoding='utf-8')}\n" for p in files)
    code = (root / "gguf-py/gguf/scripts/gguf_new_metadata.py").read_text(encoding="utf-8")
    content = docs[:DOCS_CHARS] + TASK + code + "\n```"
    req = {"messages": [{"role": "user", "content": content}],
           "temperature": 0.6, "top_p": 0.95, "top_k": 20, "seed": 1, "max_tokens": 4000,
           "chat_template_kwargs": {"enable_thinking": False}}
    return json.dumps(req, ensure_ascii=False, separators=(",", ":")).encode("utf-8")


def ppl_text(root: pathlib.Path) -> bytes:
    # read as text so a Windows checkout with CRLF line ends gives the same bytes as Linux
    return ((root / "docs/build.md").read_text(encoding="utf-8") + (root / "README.md").read_text(encoding="utf-8")).encode("utf-8")


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    root = pathlib.Path(sys.argv[1])
    out = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else ".")
    out.mkdir(parents=True, exist_ok=True)
    for name, fn in (("req_l8.json", req_l8), ("ppl_text.txt", ppl_text)):
        data = fn(root)
        (out / name).write_bytes(data)
        sha = hashlib.sha256(data).hexdigest()
        note = ""
        if name in EXPECTED:
            note = "matches the published runs" if sha == EXPECTED[name] else "DIFFERENT: check the llama.cpp commit (e3473aa5c)"
        print(f"{out / name}: {len(data)} bytes, sha256 {sha} {note}")


if __name__ == "__main__":
    main()
