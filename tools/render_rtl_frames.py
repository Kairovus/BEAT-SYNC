#!/usr/bin/env python3
"""Run Vivado XSim on the actual VHDL graphics_renderer to render exact 1280x720 HDMI PNGs.

Outputs:
    build/rtl_preview/rtl_frame_menu.png
    build/rtl_preview/rtl_frame_gameplay.png
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent


def find_vivado_bin() -> Path:
    for env_key in ("VIVADO_BIN",):
        if os.environ.get(env_key):
            return Path(os.environ[env_key])
    xvhdl = shutil.which("xvhdl") or shutil.which("xvhdl.bat")
    if xvhdl:
        return Path(xvhdl).parent
    for cand in [
        Path(r"D:\Stuff\Vivado\2026.1\Vivado\bin"),
        Path(r"C:\AMD\2026.1\Vivado\bin"),
        Path(r"C:\Xilinx\Vivado\2026.1\bin"),
    ]:
        if (cand / "xvhdl.bat").is_file():
            return cand
    raise FileNotFoundError("Could not locate Vivado bin directory containing xvhdl.bat")


def main() -> None:
    xbin = find_vivado_bin()
    out_dir = REPO_ROOT / "build" / "rtl_preview"
    out_dir.mkdir(parents=True, exist_ok=True)

    vhdl_files = [
        str(REPO_ROOT / "rtl" / "beat_sync_pkg.vhd"),
        str(REPO_ROOT / "rtl" / "graphics_renderer.vhd"),
        str(REPO_ROOT / "hardware" / "sim" / "tb_render_frame.vhd"),
    ]

    for cmd in [
        [str(xbin / "xvhdl.bat"), "--2008", *vhdl_files],
        [str(xbin / "xelab.bat"), "-debug", "off", "tb_render_frame", "-s", "sim_render_frame"],
        [str(xbin / "xsim.bat"), "sim_render_frame", "-R"],
    ]:
        res = subprocess.run(cmd, cwd=out_dir, check=False)
        if res.returncode != 0:
            sys.exit(res.returncode)

    for stem in ("rtl_frame_menu", "rtl_frame_gameplay"):
        ppm_path = out_dir / f"{stem}.ppm"
        png_path = out_dir / f"{stem}.png"
        with Image.open(ppm_path) as img:
            img.save(png_path)
        ppm_path.unlink(missing_ok=True)
        print(f"RENDERED_PNG: {png_path}")


if __name__ == "__main__":
    main()
