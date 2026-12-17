"""Build the BEAT//SYNC Vitis 2026.1 bare-metal platform (with xilffs) and PS ELF."""

from __future__ import annotations

import os
import shutil
import stat
from pathlib import Path

import vitis


def _force_remove_readonly(func, path, _exc):
    os.chmod(path, stat.S_IWRITE)
    func(path)


def main() -> None:
    repo_root = Path(os.environ.get("BEAT_SYNC_REPO", Path(__file__).resolve().parent.parent))
    xsa_path = repo_root / "BEAT-SYNC.xsa"
    ws_dir = repo_root / "vitis_ws"
    sw_include = repo_root / "software" / "include"
    sw_src = repo_root / "software" / "src"

    if not xsa_path.is_file():
        raise FileNotFoundError(f"Hardware platform not found: {xsa_path}")

    if ws_dir.exists():
        shutil.rmtree(ws_dir, onexc=_force_remove_readonly)
    ws_dir.mkdir(parents=True, exist_ok=True)

    client = vitis.create_client()
    try:
        client.set_workspace(path=str(ws_dir))

        platform = client.create_platform_component(
            name="beat_sync_plat",
            hw_design=str(xsa_path),
            os="standalone",
            cpu="ps7_cortexa9_0",
            domain_name="standalone_ps7_cortexa9_0",
        )
        domain = platform.get_domain(name="standalone_ps7_cortexa9_0")
        domain.set_lib(lib_name="xilffs")
        domain.set_config(option="lib", param="XILFFS_use_lfn", value="1", lib_name="xilffs")
        platform.build()

        xpfm = ws_dir / "beat_sync_plat" / "export" / "beat_sync_plat" / "beat_sync_plat.xpfm"
        app = client.create_app_component(
            name="beat_sync_app",
            platform=str(xpfm),
            domain="standalone_ps7_cortexa9_0",
            template="empty_application",
        )

        app_src_dir = ws_dir / "beat_sync_app" / "src"
        for hdr in sw_include.glob("*.h"):
            shutil.copy2(hdr, app_src_dir / hdr.name)
        for src in sw_src.glob("*.c"):
            shutil.copy2(src, app_src_dir / src.name)

        app.build()

        elf_path = ws_dir / "beat_sync_app" / "build" / "beat_sync_app.elf"
        if not elf_path.is_file():
            raise FileNotFoundError(f"Expected ELF was not produced: {elf_path}")
        print(f"BUILT_ELF: {elf_path} ({elf_path.stat().st_size} bytes)")
    finally:
        vitis.dispose()


if __name__ == "__main__":
    main()
