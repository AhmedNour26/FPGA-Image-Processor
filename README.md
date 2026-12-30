# FPGA Image Processing Accelerator

A Verilog image processor for the **Digilent Genesys 2**, with a Python GUI for loading images, selecting an operation, and checking the FPGA response against a software reference model.

Built for **ECEN423: Digital System Design, Nile University — Fall 2026**, project idea **10**, group **10**.

[Project report](report.pdf) · [Hardware demonstration](media/DSD-Project_test.mp4) · [Higher-quality video](https://drive.google.com/drive/folders/1CzLjZHINOnQe8oPEB-iBVMVa8nvj8Owj?usp=sharing) · [Board controls and protocol](docs/USER_GUIDE.md)

![Hardware demonstration: Sobel operation](media/test_hardware/sobel.png)

## What it does

The PC sends a **64 × 64, 8-bit grayscale image** over **115200-baud UART**. The FPGA returns 4,096 processed pixels, a 16-bin histogram, and a processing cycle count. The GUI compares all three against the Python model before reporting a match.

| Code | Operation | Parameter |
| --- | --- | --- |
| `0x01` | Invert: `255 − pixel` | Unused |
| `0x02` | Brightness with saturation to 0–255 | Signed offset, −128 to +127 |
| `0x03` | Manual binary threshold | 0–255; pixels at or above it become white |
| `0x04` | Automatic threshold using the integer frame mean | Unused |
| `0x05` | Sobel: clipped `abs(Gx) + abs(Gy)` | 0: grayscale magnitude; 1–255: binary threshold |
| `0x06` | Blur: average of the eight neighboring pixels | Unused; center pixel excluded |
| `0x07` | LFSR XOR image scrambling | Unused; fixed seed, reset each frame |
| `0x08` | Pass-through with histogram and cycle count | Unused |

Spatial operations replicate edge pixels at image boundaries. LFSR XOR demonstrates pixel scrambling; it is **not secure encryption**.

## Architecture

```mermaid
flowchart LR
    PC[Python GUI and reference model] <-->|UART| UART[UART RX / TX]
    UART <--> DP[Datapath]
    CTRL[14-state one-hot controller] -->|Control| DP
    DP -->|Status| CTRL
    DP <--> MEM[Input and output BRAM]
    DP <--> ENG[Pixel ALU / Sobel / blur / mean]
    DP <--> STATS[Histogram and cycle counter]
    BOARD[Buttons and switches] --> DP
    CTRL --> LED[LED display pages]
```

The design uses one 200 MHz clock domain. Slower events use clock enables; the simulation core is separate from the Genesys 2 differential-clock wrapper.

## Run the GUI

Use Python with Tkinter support. The project has been used with Python 3.11. Run these commands from the repository root in PowerShell:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r GUI/requirements.txt
.\.venv\Scripts\python.exe GUI/image_processor_gui.py
```

On Linux/macOS, use `.venv/bin/python` instead of `.\.venv\Scripts\python.exe`; your Python installation must include Tkinter. No environment activation or PowerShell policy change is required.

1. Click **Load image** and select `GUI/demo_images/all_operations_test.bmp`, or your own image. The GUI converts it to 64 × 64 grayscale.
2. Select an operation and its parameter.
3. Without a board, click **Preview in software**. This runs only the Python model; it does not test RTL or UART.
4. With a programmed board, select its serial port, click **Connect**, then **Process on FPGA**.
5. Check for **“FPGA response matches the Python reference model.”** The histogram total should be **4,096**.

Regenerate sample images with `python GUI/create_demo_images.py` using the environment above.

## Program or rebuild the FPGA

Target: **Genesys 2 / XC7K325T-2FFG900**, top module `fpga_img_accel_top`. The included reports were generated with **Vivado 2018.2**.

The submitted bitstream is [build/fpga_img_accel_top.bit](build/fpga_img_accel_top.bit). Connect and power the board, open Vivado Hardware Manager, connect to the hardware target, and select this file in **Program Device**. Select the board's USB-UART port separately in the GUI; its COM number depends on your computer.

To create a fresh source project, run this in the Vivado Tcl console from the repository root:

```tcl
source scripts/create_project.tcl
```

The script creates `out/vivado/fpga_image_processor.xpr`, adds RTL, constraints, and test benches, and selects `tb_system_top` for simulation. **It does not start synthesis, implementation, or bitstream generation.** Run those stages manually when ready. A rebuilt bitstream requires a new hardware check; saved reports describe the submitted build.

## Tests

The repository contains 19 unit RTL benches, one system RTL bench, and Python reference-model tests. The system bench uses 8 × 8 images and accelerated UART timing to keep simulation manageable.

Run the Python tests without installing GUI dependencies:

```powershell
python -m unittest discover -s tb/unit -p "test_*.py" -v
```

For portable RTL simulation, install Icarus Verilog with `iverilog` and `vvp` on your PATH, then run:

```powershell
python scripts/run_rtl_tests.py
```

To run one bench: `python scripts/run_rtl_tests.py --bench tb_system_top`. The runner requires an explicit `PASS:` message, rejects `FAIL:`/`FATAL:` output, applies a timeout, and saves logs under `out/tests/`. It excludes the board wrapper because its clock input uses Xilinx primitives. This tests the core, not physical board I/O.

Alternatively, use behavioral simulation in the generated Vivado project. See [development notes](docs/DEVELOPMENT.md) for verification scope and conventions.

[GitHub Actions](.github/workflows/tests.yml) runs the Python tests and Icarus RTL benches on pushes and pull requests. It does not run Vivado or hardware tests.

## Saved FPGA results

These numbers come from the reports committed in `build/`, not a new run performed by the README tooling.

| Metric | Saved result |
| --- | ---: |
| Slice LUTs, placed | 685 / 203,800 |
| Slice registers | 742 / 407,600 |
| Block RAM tiles | 2 / 445 |
| Clock constraint | 200 MHz / 5 ns |
| Worst setup slack | +1.480 ns |
| Worst hold slack | +0.093 ns |
| Setup and hold failing endpoints | 0 |
| Estimated on-chip power | 0.223 W |

Sources: [utilization](build/fpga_img_accel_top_utilization_placed.rpt), [routed timing](build/fpga_img_accel_top_timing_summary_routed.rpt), [DRC](build/fpga_img_accel_top_drc_routed.rpt), [power](build/fpga_img_accel_top_power_routed.rpt).

**Timing scope:** the report still lists 12 input ports and 9 output ports without I/O delays. Positive internal slack does not establish complete external-interface timing coverage. Power has low estimation confidence and is not a board power measurement.

For 4,096 pixels, expected processing counts are 28,673 cycles for point operations, 40,961 for automatic threshold, and 61,441 for Sobel/blur. These exclude UART transfer time. At 115200 baud, request plus response takes approximately 0.714 seconds on the wire.

## Repository layout

```text
src/       23 Verilog modules: common, control, engines, memory, top, uart
tb/        Unit/system test benches and Python reference-model tests
xdc/       Genesys 2 pin assignments and clock constraint
GUI/       Tkinter interface, reference model, dependencies, sample images
scripts/   Project creation and portable RTL test runner
docs/      Board/protocol guide and development notes
build/     Submitted bitstream and reports (kept in Git)
media/     Demo video, hardware/Vivado captures, presentation
report.pdf Course project report
out/       Local generated projects and test output (ignored)
```

## License and acknowledgments

The repository includes an [MIT license](LICENSE). ECEN423 supplied helper material for clock enables, button conditioning, LFSR, and the Genesys 2 clock input. See the report for course references. The team should confirm redistribution terms for reused course material before a public release; the repository license does not override third-party terms.

