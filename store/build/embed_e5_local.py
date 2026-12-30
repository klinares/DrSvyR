"""embed_e5_local.py: vectors from intfloat/e5-large-v2, run on this machine. No key, no network call:
the model files must already be in the Hugging Face cache (the script never downloads).

  python build/embed_e5_local.py <in.csv> <out_stem> <passage|query>

in.csv has columns id and text. Writes <out_stem>.f32 (float32, rows x 1024, row order of in.csv,
each vector of length 1) and <out_stem>.json (model, dimensions, prefix, rows, how many texts were
cut at the 512-token limit). The model card's rule: every text gets the prefix "passage: " or
"query: "; vectors are the mean of the last hidden states over the tokens, then normalised.
A run that is stopped goes on from where it was when started again with the same arguments.
"""
import csv, json, os, sys, time
import numpy as np, torch
from transformers import AutoModel, AutoTokenizer

MODEL = "intfloat/e5-large-v2"
DIM, MAX_TOKENS, BATCH = 1024, 512, 16
PREFIX = {"passage": "passage: ", "query": "query: "}

def main(src, stem, kind):
    csv.field_size_limit(10**9)
    rows = list(csv.DictReader(open(src, encoding="utf-8", newline="")))
    texts = [PREFIX[kind] + r["text"] for r in rows]
    tok = AutoTokenizer.from_pretrained(MODEL, local_files_only=True)
    model = AutoModel.from_pretrained(MODEL, local_files_only=True).eval()
    done_file = stem + ".done"
    done = np.zeros(len(texts), dtype=bool)
    if os.path.exists(done_file) and os.path.exists(stem + ".f32"):
        done = np.fromfile(done_file, dtype=bool)
    out = np.memmap(stem + ".f32", dtype=np.float32, mode="r+" if done.any() else "w+", shape=(len(texts), DIM))
    order = sorted(np.flatnonzero(~done), key=lambda i: len(texts[i]))   # like lengths together: less padding
    cut, t0 = 0, time.time()
    for b in range(0, len(order), BATCH):
        idx = order[b:b + BATCH]
        batch = [texts[i] for i in idx]
        enc = tok(batch, max_length=MAX_TOKENS, padding=True, truncation=True, return_tensors="pt")
        cut += sum(len(x) > MAX_TOKENS for x in tok(batch, truncation=False)["input_ids"])
        with torch.no_grad():
            h = model(**enc).last_hidden_state
        m = enc["attention_mask"].unsqueeze(-1).to(h.dtype)
        v = torch.nn.functional.normalize((h * m).sum(1) / m.sum(1), p=2, dim=1)
        out[idx] = v.numpy()
        done[idx] = True
        if (b // BATCH) % 20 == 0:
            out.flush(); done.tofile(done_file)
            n = b + len(idx)
            print(f"{n}/{len(order)} texts, {time.time() - t0:.0f} s, about {(time.time() - t0) / n * (len(order) - n) / 60:.0f} min left", flush=True)
    out.flush(); done.tofile(done_file)
    old = json.load(open(stem + ".json")) if os.path.exists(stem + ".json") else {}
    json.dump({"model": MODEL, "dimensions": DIM, "prefix": PREFIX[kind], "max_tokens": MAX_TOKENS, "pooling": "mean, normalised",
               "rows": len(texts), "cut_at_limit": cut + old.get("cut_at_limit", 0) if done.all() and old.get("rows") != len(texts) else cut + old.get("cut_at_limit", 0),
               "run_on": "this machine, transformers " + __import__("transformers").__version__}, open(stem + ".json", "w"), indent=1)
    print(f"done: {len(texts)} vectors, {cut} texts cut at {MAX_TOKENS} tokens this run")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
