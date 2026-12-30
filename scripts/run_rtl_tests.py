"""Run the portable RTL benches with Icarus, preserving explicit PASS/FAIL logs."""
import argparse
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bench", help="Run one test module, e.g. tb_system_top")
    parser.add_argument("--timeout", type=int, default=120,
                        help="Timeout in seconds for each compile/simulation (default: 120)")
    args = parser.parse_args()
    benches = sorted((ROOT / "tb").rglob("tb_*.v"))
    if args.bench:
        benches = [path for path in benches if path.stem == args.bench]
        if not benches:
            parser.error("Unknown bench: " + args.bench)
    if args.timeout <= 0:
        parser.error("--timeout must be positive")
    compiler, simulator = shutil.which("iverilog"), shutil.which("vvp")
    if not compiler or not simulator:
        parser.exit(2, "Install Icarus Verilog and put iverilog and vvp on PATH.\n")

    # The benches instantiate the portable core, not Xilinx IBUFDS/BUFG.
    sources = sorted(path for path in (ROOT / "src").rglob("*.v")
                     if path.name not in {"clk_genesys2.v", "fpga_img_accel_top.v"})
    output_dir = ROOT / "out" / "tests"
    output_dir.mkdir(parents=True, exist_ok=True)
    failures = []
    for bench in benches:
        binary = output_dir / (bench.stem + ".vvp")
        transcript = ""
        passed = False
        try:
            compile_result = subprocess.run(
                [compiler, "-g2012", "-s", bench.stem, "-o", str(binary),
                 *map(str, sources), str(bench)],
                cwd=ROOT, capture_output=True, text=True, timeout=args.timeout)
            transcript += compile_result.stdout + compile_result.stderr
            if compile_result.returncode == 0:
                result = subprocess.run([simulator, str(binary)], cwd=output_dir,
                                        capture_output=True, text=True, timeout=args.timeout)
                transcript += result.stdout + result.stderr
                passed = (result.returncode == 0
                          and re.search(r"\bPASS:\s*" + re.escape(bench.stem) + r"\b", transcript)
                          and not re.search(r"\b(?:FAIL|FATAL|ERROR):", transcript, re.I))
        except subprocess.TimeoutExpired:
            transcript += "\nERROR: test exceeded timeout.\n"
        except OSError as exc:
            transcript += "\nERROR: " + str(exc) + "\n"
        (output_dir / (bench.stem + ".log")).write_text(transcript, encoding="utf-8")
        print(("PASS" if passed else "FAIL") + ": " + bench.stem)
        if not passed:
            failures.append(bench.stem)
    print(f"{len(benches) - len(failures)}/{len(benches)} benches passed. Logs: {output_dir}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
