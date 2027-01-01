# Following one Sobel frame through the FPGA

[Back to the project](../README.md) · [UART and board controls](USER_GUIDE.md) · [Recorded result](../media/test_hardware/sobel.png)

## Compare the reference and the board

Load [all_operations_test.bmp](../GUI/demo_images/all_operations_test.bmp), select Sobel and set the parameter to zero. This returns a grayscale edge magnitude. A positive parameter turns the same magnitude into a binary mask.

![Reference input, Sobel edges and histogram](sobel-reference.svg)

The [Python model](../GUI/golden_model.py) clamps coordinates at the border, computes the horizontal and vertical gradients and clips their summed absolute values to 255. For this frame it predicts the following histogram.

| Bin indices | Counts in ascending bin order |
| --- | --- |
| 0–3 | 1538, 40, 32, 25 |
| 4–7 | 932, 10, 2, 2 |
| 8–11 | 13, 14, 2, 0 |
| 12–15 | 4, 1, 24, 1457 |

The counts sum to 4,096. Bin 15 includes intensities 240–255, so its 1,457 pixels may include both strong edges and clipped values. Equal histograms alone cannot detect swapped pixels. The [GUI](../GUI/image_processor_gui.py) also compares the full row-major pixel array and the processing count.

For a board check, use **Process on FPGA** and look for the model-match message. The [video](../media/DSD-Project_test.mp4) shows inversion around 00:18, Sobel around 00:58, pass-through around 01:16 and the board around 01:23. The values above are software predictions. The recording does not provide a raw UART trace.

## How the controller schedules a frame

The state numbers below are bit indices in [main_ctrl_fsm.v](../src/control/main_ctrl_fsm.v). The [datapath](../src/control/img_datapath.v) returns completion signals to that controller.

| State bits | Action | Transition |
| --- | --- | --- |
| 0–2 | Capture command 0x05, parameter 0x00 and 4,096 pixels | Last input byte clears the cycle counter and starts processing |
| 3 | Clear the histogram and initialize frame state | Sobel goes to 6. Automatic threshold takes a preliminary pass through 4–5 |
| 6 | Fetch a 3 × 3 neighborhood from synchronous input memory | Window counter 9 asserts win_done |
| 7 | Compute the result | comp_done asserts when the compute counter reaches 3 |
| 8 | Store the result and update its histogram bin | Loop to 6 for another pixel or go to 10 after the last pixel |
| 9–10 | Wait for the transmitter and launch output pixels | After the last pixel, go to 12 |
| 11–13 | Transmit 32 histogram bytes and four cycle-count bytes | Wait for the final byte to clear before signaling completion |

## Why 61,441 cycles?

The [window generator](../src/engines/window_addr_gen.v) takes one initial memory cycle followed by nine valid samples. Each pixel then takes four compute cycles and one write cycle. The [cycle counter](../src/engines/cycle_counter.v) counts states 3–8, including a single initialization cycle per frame.

| Path | Cycles per pixel | Frame cycles | Time at 200 MHz |
| --- | ---: | ---: | ---: |
| Point operations | 2 fetch + 4 compute + 1 write | 28,673 | 143.365 µs |
| Automatic threshold | 3 preliminary + 7 point | 40,961 | 204.805 µs |
| Sobel and blur | 10 fetch + 4 compute + 1 write | 61,441 | 307.205 µs |

The request and reply total 8,230 bytes. At ten bits per byte with 8N1 framing, 82,300 bits take 714.4 ms at 115200 baud, before host delays. The counter excludes this transfer time.

## What happens if a frame stops arriving?

If the receiver times out in state 1 or 2, the controller returns to idle. The [system bench](../tb/system/tb_system_top.v) sends only ten pixels, waits past the timeout, checks the error flag and idle status, then sends a complete inversion request. It uses an 8 × 8 frame and accelerated UART timing. Use the [board guide](USER_GUIDE.md) for the 64 × 64 hardware procedure.
