"""Offline, optional recording session. Reuse the train PA's existing Serena preset."""
import argparse
import json
import os
import random
from pathlib import Path

os.environ["HF_HUB_OFFLINE"] = "1"
os.environ["TOKENIZERS_PARALLELISM"] = "false"
import numpy as np
import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

# One performance per connected thought; keep the delivery quite ordinary.
LINES = [
    "各位乘客，欢迎来到零七号安全区。",
    "手机请随身保管。区内没有信号，打开任务，离线也能查看入住流程。",
    "座位下的工具箱和随车物资，将送到设备仓，存入B零七号柜。",
    "下车后，请先到接待台，核对姓名和物品。签收后，留好副联，凭单取回。",
    "接下来，请到右边找陈医生体检。",
    "再去配餐台领饭，在右侧的绿餐垫上用餐。每人一份，餐票请留到明早。",
    "请按腕带上的床号就寝。进屋后，记得从里面关好门。",
    "今晚，请安心休息。",
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("project", type=Path)
    ap.add_argument("weights", type=Path)
    ap.add_argument("out", type=Path)
    ap.add_argument("--device", choices=["cpu", "cuda:0"], default="cpu")
    ap.add_argument("--take", type=int, default=0)
    ap.add_argument("--lines", nargs="+", type=int, default=range(len(LINES)))
    args = ap.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    manifest = json.loads((args.project / "assets/voice/qwen/manifest.json").read_text("utf-8"))
    pa = next(x for x in manifest["lines"].values() if x["name"] == "车内广播")
    torch.set_num_threads(4)
    if args.device == "cuda:0" and torch.cuda.mem_get_info()[0] < 5500 * 1024**2:
        raise RuntimeError("Recording needs 5.5 GiB of available graphics memory")
    model = Qwen3TTSModel.from_pretrained(str(args.weights.resolve()), device_map=args.device,
                                        dtype=torch.bfloat16, attn_implementation="sdpa",
                                        local_files_only=True)
    for index in args.lines:
        out = args.out / f"{index}.wav"
        if out.exists():
            raise FileExistsError(out)
        seed = 1207 + args.take * 100 + index
        torch.manual_seed(seed)
        np.random.seed(seed)
        random.seed(seed)
        print("recording", index, LINES[index], flush=True)
        with torch.inference_mode():
            waves, rate = model.generate_custom_voice(
                text=LINES[index], speaker=pa["speaker"], language="Chinese",
                instruct=pa["instruct"], temperature=.72, top_p=.92,
                max_new_tokens=230)
        wave = np.asarray(waves[0], dtype="float32")
        if not np.isfinite(wave).all() or np.max(abs(wave)) < .002:
            raise ValueError("Empty take")
        sf.write(out, wave, rate)
        print(out.name, round(len(wave) / rate, 3), rate, flush=True)


if __name__ == "__main__":
    main()
