# Development and verification

[Back to README](../README.md)

## Source map

| Folder | Modules |
| --- | --- |
| `src/common` | `btn_pulse`, `clk_genesys2`, `lfsr16`, `rst_sync`, `sw_sync`, `tick_gen` |
| `src/control` | `main_ctrl_fsm`, `img_datapath` |
| `src/engines` | `auto_thresh_acc`, `box_blur_unit`, `cycle_counter`, `pixel_alu`, `sobel_unit`, `window_addr_gen`, `window_reg_bank` |
| `src/memory` | `img_bram`, `hist_bank` |
| `src/top` | `fpga_img_accel_core`, `fpga_img_accel_top`, `led_display_mux` |
| `src/uart` | `uart_baud_gen`, `uart_rx`, `uart_tx` |

The main controller separates sequencing from datapath operations. Input and output memories preserve the original image for reruns. Window generation clamps boundary coordinates. Mean accumulation, histogram updates, and cycle counting are explicit hardware blocks.

## What each check establishes

- Python unit tests check reference-model arithmetic and invariants. They do not simulate RTL.
- RTL unit benches check individual modules and small groups of modules.
- `tb_system_top` drives the UART-facing core and checks complete replies, error/timeout behavior, and local runs using reduced image dimensions. It does not instantiate the physical clock-input wrapper.
- Vivado implementation reports establish resource use and timing for the saved implementation, subject to the constraints actually supplied.
- Hardware video and screenshots document the recorded board demo. They are separate from software preview evidence.

The RTL runner checks explicit PASS/FAIL output because several existing benches call `$finish` on failure, which can otherwise return a successful process exit code. A missing PASS marker also fails the runner. Logs and executables go into ignored `out/tests/`.

## Changing the design

1. Update RTL and the software reference if operation semantics change.
2. Run the Python tests and relevant RTL benches; run the system bench for protocol/controller changes.
3. Rebuild with Vivado when ready. The project-creation script does not launch runs or overwrite an existing project.
4. Review constraints, DRC, timing coverage, and implementation results; then test the new bitstream on the board.
5. If replacing the submitted files under `build/`, replace the matching reports too and record the source commit and tool version. Do not pair an old bitstream with new timing claims.

## Remaining engineering improvements

- Review the external-I/O timing strategy. The saved report lists missing input/output delays; do not silence these with arbitrary delays or broad false paths.
- Add packet framing/checksums and more robust recovery if the UART protocol is expanded.
- Add a GUI receiver mode if button-triggered reruns need to appear automatically in the app.
- Record a bitstream/source commit manifest on the next deliberate build. Existing evidence alone does not establish a reproducible source hash.
- Confirm the reuse/redistribution terms of course-provided helpers and retain relevant attribution.

## Repository conventions

Keep portable source, tests, constraints, demo inputs, and selected final evidence in Git. Use `out/` for new generated projects and logs. Python caches, virtual environments, and Vivado working directories are ignored.

The existing report, video, slides, and bitstream are retained for the course submission. For future versions, GitHub Releases are a suitable place for versioned binary deliverables; avoid repeatedly committing large generated artifacts. The current files do not require rewriting repository history.

Suggested GitHub About description:

> Verilog image-processing accelerator for Genesys 2 with eight operations, UART, a Python GUI, and self-checking test benches.

Suggested topics: `fpga`, `verilog`, `image-processing`, `genesys2`, `uart`, `vivado`, `tkinter`, `digital-design`.
