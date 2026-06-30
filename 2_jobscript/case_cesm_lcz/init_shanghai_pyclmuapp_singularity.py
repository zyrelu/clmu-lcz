#!/usr/bin/env python3

from __future__ import annotations

import argparse
from pathlib import Path

from pyclmuapp import usp_clmu


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Initialize a pyclmuapp singularity workspace without pulling a new container image. "
            "This bypasses the pyclmuapp CLI bool-parsing issue for --has_container False."
        )
    )
    parser.add_argument(
        "--pwd",
        type=Path,
        default=Path("/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/pyclmuapp_shanghai"),
        help="Workspace root for the pyclmuapp run directory.",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    args.pwd.mkdir(parents=True, exist_ok=True)

    usp = usp_clmu(pwd=str(args.pwd / "workdir"), container_type="singularity")
    print("pyclmuapp singularity workspace initialized")
    print(f"pwd={args.pwd}")
    print(f"input_path={usp.input_path}")
    print(f"output_path={usp.output_path}")
    print(f"log_path={usp.log_path}")
    print(f"scripts_path={usp.scripts_path}")
    print("No container pull was requested.")


if __name__ == "__main__":
    main()