# Board controls and UART protocol

[Back to README](../README.md)

## First hardware transaction

1. Program the Genesys 2 using the submitted bitstream or your verified rebuild.
2. Press the active-low CPU reset button. Keep SW7 off for the initial GUI demo.
3. Open the GUI, refresh the serial ports, and select the board's USB-UART port.
4. Connect, load `GUI/demo_images/all_operations_test.bmp`, and run Invert with **Process on FPGA**.
5. Confirm the match message, output image, histogram total of 4,096, and cycle count of 28,673.
6. Try brightness with +40 and −40, manual threshold 128, automatic threshold, Sobel with parameter 0, blur, LFSR XOR, and pass-through.

The GUI resends the loaded source image for each transaction; it does not automatically chain operations on the displayed output.

## Buttons and switches

| Control | Meaning |
| --- | --- |
| CPU RESET | Active-low reset; clears state and the loaded-image-valid flag |
| BTNC | Start a local rerun when SW7 is on and a complete image is loaded; use while idle |
| BTNL / BTNR | Previous / next LED page; pages wrap from 0 to 5 |
| BTNU / BTND | Present in the board wrapper but unused by the core |
| SW7 | Enable local runs from BTNC; also shown on status LEDs |
| SW[2:0] | Local operation selector: binary 000–111 maps to opcodes 01–08 |
| SW[6:4] | Local parameter: switch value multiplied by 32, giving byte values 0,32,…,224 |
| SW3 | Unused |

Local brightness interprets that parameter byte as signed, so 128,160,192,224 mean −128,−96,−64,−32. Local runs process the preserved input image, not the previous output. Load an image through UART first.

**GUI limitation:** the GUI reads replies only for transactions it initiates. A BTNC rerun sends its own reply, but the GUI does not automatically display that unsolicited result. Use the LEDs or a separate protocol-aware serial client for local-run demonstrations. Do not press BTNC during a GUI transaction.

## LED pages

BTNL/BTNR choose a page. Reset selects page 0. The page number itself is not separately displayed.

| Page | LED[7:0] |
| --- | --- |
| 0 | `{busy, any_error, SW7, image_valid, controller_state[3:0]}` |
| 1 | `{frame_error, timeout_error, command_error, 0, command[3:0]}` |
| 2 | Processing cycle count bits [31:24] |
| 3 | Processing cycle count bits [23:16] |
| 4 | Processing cycle count bits [15:8] |
| 5 | Processing cycle count bits [7:0] |

Pin assignments and I/O standards are in [genesys2_master.xdc](../xdc/genesys2_master.xdc). Keep the mixed bank voltages as supplied; not all switches/buttons use the same standard as the LEDs.

## Serial framing

UART: **115200 baud, 8 data bits, no parity, 1 stop bit (8N1)**. Pixel order is row-major, top-left first. For the default 64 × 64 build:

| Request field | Bytes |
| --- | ---: |
| Operation code | 1 |
| Parameter byte (two's complement for brightness) | 1 |
| Input pixels | 4,096 |
| **Total** | **4,098** |

| Response field | Bytes |
| --- | ---: |
| Output pixels | 4,096 |
| Sixteen histogram counts, 16-bit unsigned, big-endian | 32 |
| Processing cycle count, 32-bit unsigned, big-endian | 4 |
| **Total** | **4,132** |

Each histogram bin spans 16 intensities: bin 0 covers 0–15; bin 15 covers 240–255. The protocol has no packet header or checksum. Send one complete request, wait for its response, then send the next. Reset after a malformed transaction if synchronization is uncertain.

## Troubleshooting

- **`python`/`py` not found:** use the actual Python interpreter path or install Python with Tkinter. The `py` launcher is optional.
- **Pillow fails to build:** use a standard CPython environment with a compatible binary wheel. An MSYS2/MinGW Python installation may require a different package workflow. Check `python -c "import sys; print(sys.executable)"`.
- **Missing dependency message:** install `GUI/requirements.txt` using the same interpreter that starts the GUI.
- **Port missing or busy:** check board power and USB-UART connection, refresh ports, and close other serial terminals. The JTAG target and UART COM port are separate connections.
- **Response timeout:** verify the bitstream, reset, baud setting, and serial port. The GUI expects all 4,132 reply bytes.
- **Pixel/statistics mismatch:** retain the error, operation, parameter, and input image. The GUI checks pixels, histogram, and cycles, so a displayed image alone is not sufficient evidence of a passing transaction.
- **Software preview works but board does not:** preview verifies only the Python image algorithm. It cannot prove FPGA programming or UART communication.
