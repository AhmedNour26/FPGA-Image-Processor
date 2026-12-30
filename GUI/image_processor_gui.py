import queue
import threading
import time
import tkinter as tk
from pathlib import Path
from tkinter import filedialog, messagebox, ttk

try:
    import serial
    from serial.tools import list_ports
except ImportError:
    serial = None
    list_ports = None

try:
    from PIL import Image, ImageTk
except ImportError:
    Image = None
    ImageTk = None

from golden_model import golden


IMAGE_SIZE = 64
PIXEL_COUNT = IMAGE_SIZE * IMAGE_SIZE
BAUD_RATE = 115200
OPERATIONS = {
    "Invert (01)": (0x01, "Invert each pixel"),
    "Brightness (02)": (0x02, "Signed brightness offset, -128 to 127"),
    "Manual threshold (03)": (0x03, "Set pixels at or above the threshold to white"),
    "Auto threshold (04)": (0x04, "Threshold at the image mean"),
    "Sobel (05)": (0x05, "Edge magnitude; parameter 0 gives grayscale edges"),
    "Box blur (06)": (0x06, "Average the eight neighboring pixels"),
    "LFSR XOR (07)": (0x07, "XOR pixels with the frame LFSR sequence"),
    "Pass through (08)": (0x08, "Copy pixels and return statistics"),
}


class ImageProcessorApp:
    def __init__(self, root):
        self.root = root
        self.root.title("FPGA Image Processor")
        self.root.geometry("1040x760")
        self.root.minsize(820, 620)
        self.port = None
        self.source_image = None
        self.source_path = None
        self.source_photo = None
        self.output_photo = None
        self.busy = False
        self.results = queue.Queue()

        self.port_var = tk.StringVar()
        self.operation_var = tk.StringVar(value="Invert (01)")
        self.parameter_var = tk.StringVar(value="0")
        self.status_var = tk.StringVar(value="Load a grayscale image and connect to the FPGA.")
        self.image_info_var = tk.StringVar(value="No image loaded")
        self.result_info_var = tk.StringVar(value="No result yet")

        self._build_ui()
        self.refresh_ports()
        self.root.after(100, self._poll_results)
        self.root.protocol("WM_DELETE_WINDOW", self._close)

        if serial is None or Image is None:
            missing = []
            if serial is None:
                missing.append("pyserial")
            if Image is None:
                missing.append("Pillow")
            self.status_var.set("Install dependencies: " + ", ".join(missing))

    def _build_ui(self):
        style = ttk.Style()
        style.configure("Title.TLabel", font=("Segoe UI", 17, "bold"))
        style.configure("Section.TLabel", font=("Segoe UI", 11, "bold"))
        style.configure("Status.TLabel", padding=(8, 5))

        outer = ttk.Frame(self.root, padding=14)
        outer.pack(fill="both", expand=True)

        ttk.Label(outer, text="FPGA Image Processor", style="Title.TLabel").pack(anchor="w")
        ttk.Label(
            outer,
            text="Genesys 2 · 64 × 64 grayscale · UART 115200 baud",
        ).pack(anchor="w", pady=(2, 12))

        controls = ttk.LabelFrame(outer, text="Connection and operation", padding=10)
        controls.pack(fill="x")

        ttk.Label(controls, text="Serial port").grid(row=0, column=0, sticky="w")
        self.port_box = ttk.Combobox(controls, textvariable=self.port_var, width=20)
        self.port_box.grid(row=0, column=1, padx=(8, 6), sticky="w")
        self.refresh_button = ttk.Button(controls, text="Refresh", command=self.refresh_ports)
        self.refresh_button.grid(row=0, column=2, padx=4)
        self.connect_button = ttk.Button(controls, text="Connect", command=self.toggle_connection)
        self.connect_button.grid(row=0, column=3, padx=(4, 18))

        ttk.Label(controls, text="Operation").grid(row=0, column=4, sticky="w")
        self.operation_box = ttk.Combobox(
            controls,
            textvariable=self.operation_var,
            values=list(OPERATIONS),
            state="readonly",
            width=24,
        )
        self.operation_box.grid(row=0, column=5, padx=(8, 12), sticky="w")
        self.operation_box.bind("<<ComboboxSelected>>", self._operation_changed)

        ttk.Label(controls, text="Parameter").grid(row=0, column=6, sticky="w")
        self.parameter_entry = ttk.Entry(controls, textvariable=self.parameter_var, width=10)
        self.parameter_entry.grid(row=0, column=7, padx=(8, 0), sticky="w")
        ttk.Label(controls, text="byte / signed for brightness").grid(row=1, column=6, columnspan=2, sticky="w", pady=(4, 0))

        actions = ttk.Frame(outer)
        actions.pack(fill="x", pady=10)
        self.load_button = ttk.Button(actions, text="Load image…", command=self.load_image)
        self.load_button.pack(side="left")
        self.run_button = ttk.Button(actions, text="Process on FPGA", command=self.process_image, state="disabled")
        self.run_button.pack(side="left", padx=8)
        self.preview_button = ttk.Button(actions, text="Preview in software", command=self.preview_image, state="disabled")
        self.preview_button.pack(side="left")
        ttk.Label(actions, textvariable=self.image_info_var).pack(side="left", padx=12)

        previews = ttk.Frame(outer)
        previews.pack(fill="both", expand=True)
        source_frame = ttk.LabelFrame(previews, text="Input", padding=8)
        output_frame = ttk.LabelFrame(previews, text="FPGA output", padding=8)
        source_frame.pack(side="left", fill="both", expand=True, padx=(0, 5))
        output_frame.pack(side="left", fill="both", expand=True, padx=(5, 0))

        self.source_view = ttk.Label(source_frame, text="Load an image to preview it", anchor="center")
        self.source_view.pack(fill="both", expand=True)
        self.output_view = ttk.Label(output_frame, text="Processed image will appear here", anchor="center")
        self.output_view.pack(fill="both", expand=True)

        results_frame = ttk.LabelFrame(outer, text="Result statistics", padding=8)
        results_frame.pack(fill="x", pady=(10, 0))
        self.histogram_canvas = tk.Canvas(results_frame, height=125, background="white", highlightthickness=1, highlightbackground="#c8c8c8")
        self.histogram_canvas.pack(fill="x")
        ttk.Label(results_frame, textvariable=self.result_info_var).pack(anchor="w", pady=(5, 0))

        self.status_label = ttk.Label(outer, textvariable=self.status_var, style="Status.TLabel", relief="sunken", anchor="w")
        self.status_label.pack(fill="x", pady=(10, 0))

    def refresh_ports(self):
        if list_ports is None:
            self.port_box["values"] = []
            return
        ports = [port.device for port in list_ports.comports()]
        self.port_box["values"] = ports
        if self.port_var.get() not in ports and ports and self.port is None:
            self.port_var.set(ports[0])
        if not ports and self.port is None:
            self.port_var.set("")

    def toggle_connection(self):
        if self.port is not None:
            try:
                self.port.close()
            except serial.SerialException:
                pass
            self.port = None
            self.connect_button.configure(text="Connect")
            self.status_var.set("Disconnected.")
            self._update_run_state()
            return

        if serial is None:
            messagebox.showerror("Missing dependency", "Install pyserial to use the serial connection.")
            return
        port_name = self.port_var.get().strip()
        if not port_name:
            messagebox.showerror("Select a port", "Choose the COM port connected to the FPGA.")
            return
        try:
            self.port = serial.Serial(port_name, BAUD_RATE, timeout=0.1, write_timeout=3)
        except serial.SerialException as exc:
            messagebox.showerror("Connection failed", str(exc))
            self.port = None
            return
        self.connect_button.configure(text="Disconnect")
        self.status_var.set(f"Connected to {port_name} at {BAUD_RATE} baud.")
        self._update_run_state()

    def load_image(self):
        if Image is None:
            messagebox.showerror("Missing dependency", "Install Pillow to load and resize images.")
            return
        path = filedialog.askopenfilename(
            title="Choose an image",
            filetypes=[("Image files", "*.png *.jpg *.jpeg *.bmp *.gif *.tif *.tiff"), ("All files", "*.*")],
        )
        if not path:
            return
        try:
            with Image.open(path) as image:
                self.source_image = image.convert("L").resize((IMAGE_SIZE, IMAGE_SIZE), Image.Resampling.LANCZOS)
        except Exception as exc:
            messagebox.showerror("Could not load image", str(exc))
            return
        self.source_path = Path(path)
        self.source_photo = self._make_photo(self.source_image)
        self.source_view.configure(image=self.source_photo, text="")
        self.image_info_var.set(f"{self.source_path.name} · converted to 64 × 64 grayscale")
        self.status_var.set("Image ready. Choose an operation and process it on the FPGA.")
        self._update_run_state()

    def _operation_changed(self, _event=None):
        self.parameter_entry.configure(state="normal")
        if self.operation_var.get().startswith("Auto threshold") or self.operation_var.get().startswith("Box blur") or self.operation_var.get().startswith("LFSR") or self.operation_var.get().startswith("Pass through") or self.operation_var.get().startswith("Invert"):
            self.parameter_var.set("0")
            self.parameter_entry.configure(state="disabled")

    def _read_parameter(self):
        operation = OPERATIONS[self.operation_var.get()][0]
        raw_value = self.parameter_var.get().strip()
        signless = raw_value[1:] if raw_value.startswith(("+", "-")) else raw_value
        base = 16 if signless.lower().startswith("0x") else 10
        try:
            value = int(raw_value, base)
        except ValueError as exc:
            raise ValueError("Enter the parameter as a decimal byte or 0x-prefixed hexadecimal byte.") from exc
        if operation == 0x02:
            if not -128 <= value <= 127:
                raise ValueError("Brightness offset must be from -128 to 127.")
            return value & 0xFF
        if not 0 <= value <= 255:
            raise ValueError("Parameter must be from 0 to 255.")
        return value

    def process_image(self):
        if self.busy or self.port is None or self.source_image is None:
            return
        try:
            parameter = self._read_parameter()
        except ValueError as exc:
            messagebox.showerror("Invalid parameter", str(exc))
            return
        command = OPERATIONS[self.operation_var.get()][0]
        pixels = list(self.source_image.getdata())
        self.busy = True
        self._update_run_state()
        self.status_var.set("Sending one frame and waiting for the FPGA response…")
        worker = threading.Thread(target=self._run_transaction, args=(command, parameter, pixels), daemon=True)
        worker.start()

    def preview_image(self):
        if self.busy or self.source_image is None:
            return
        try:
            parameter = self._read_parameter()
        except ValueError as exc:
            messagebox.showerror("Invalid parameter", str(exc))
            return
        command = OPERATIONS[self.operation_var.get()][0]
        pixels = list(self.source_image.getdata())
        self.busy = True
        self._update_run_state()
        self.status_var.set("Running the Python reference model; no FPGA or UART is used…")
        worker = threading.Thread(target=self._run_preview, args=(command, parameter, pixels), daemon=True)
        worker.start()

    def _run_preview(self, command, parameter, pixels):
        image = [pixels[row * IMAGE_SIZE:(row + 1) * IMAGE_SIZE] for row in range(IMAGE_SIZE)]
        output, histogram, cycles = golden(command, parameter, image)
        flat_output = [pixel for row in output for pixel in row]
        self.results.put((True, flat_output, histogram, cycles, "Software preview only; FPGA RTL and UART were not checked."))

    def _run_transaction(self, command, parameter, pixels):
        try:
            request = bytes((command, parameter)) + bytes(pixels)
            self.port.reset_input_buffer()
            self.port.write(request)
            self.port.flush()
            expected_length = PIXEL_COUNT + 32 + 4
            response = self._read_exact(expected_length, timeout=30)
            output = list(response[:PIXEL_COUNT])
            histogram = [int.from_bytes(response[PIXEL_COUNT + 2 * index:PIXEL_COUNT + 2 * index + 2], "big") for index in range(16)]
            cycles = int.from_bytes(response[-4:], "big")
            expected_output, expected_histogram, expected_cycles = golden(command, parameter, [pixels[row * IMAGE_SIZE:(row + 1) * IMAGE_SIZE] for row in range(IMAGE_SIZE)])
            expected_flat = [pixel for row in expected_output for pixel in row]
            if output != expected_flat:
                mismatch = next(index for index, pair in enumerate(zip(output, expected_flat)) if pair[0] != pair[1])
                raise RuntimeError(f"Pixel mismatch at index {mismatch}: FPGA {output[mismatch]:02X}, model {expected_flat[mismatch]:02X}.")
            if histogram != expected_histogram:
                raise RuntimeError("Histogram returned by the FPGA does not match the Python reference model.")
            if cycles != expected_cycles:
                raise RuntimeError(f"Cycle count mismatch: FPGA {cycles}, model {expected_cycles}.")
            self.results.put((True, output, histogram, cycles, "FPGA response matches the Python reference model."))
        except Exception as exc:
            self.results.put((False, None, None, None, str(exc)))

    def _read_exact(self, length, timeout):
        data = bytearray()
        deadline = time.monotonic() + timeout
        while len(data) < length and time.monotonic() < deadline:
            chunk = self.port.read(length - len(data))
            if chunk:
                data.extend(chunk)
        if len(data) != length:
            raise TimeoutError(f"Timed out: received {len(data)} of {length} response bytes.")
        return bytes(data)

    def _poll_results(self):
        try:
            while True:
                success, output, histogram, cycles, message = self.results.get_nowait()
                self.busy = False
                if success:
                    image = Image.new("L", (IMAGE_SIZE, IMAGE_SIZE))
                    image.putdata(output)
                    self.output_photo = self._make_photo(image)
                    self.output_view.configure(image=self.output_photo, text="")
                    self._draw_histogram(histogram)
                    self.result_info_var.set(f"Cycles: {cycles:,}    Histogram total: {sum(histogram):,} / {PIXEL_COUNT:,}")
                    self.status_var.set(message)
                else:
                    self.status_var.set("Transaction failed: " + message)
                    messagebox.showerror("FPGA transaction failed", message)
                self._update_run_state()
        except queue.Empty:
            pass
        self.root.after(100, self._poll_results)

    def _make_photo(self, image):
        preview = image.resize((256, 256), Image.Resampling.NEAREST)
        return ImageTk.PhotoImage(preview)

    def _draw_histogram(self, histogram):
        canvas = self.histogram_canvas
        canvas.delete("all")
        width = max(canvas.winfo_width(), 400)
        height = 125
        max_count = max(histogram) if histogram else 1
        margin = 8
        gap = 4
        bar_width = (width - 2 * margin - 15 * gap) / 16
        for index, count in enumerate(histogram):
            x0 = margin + index * (bar_width + gap)
            x1 = x0 + bar_width
            bar_height = (height - 30) * count / max_count if max_count else 0
            y0 = height - 20 - bar_height
            canvas.create_rectangle(x0, y0, x1, height - 20, fill="#2878c8", outline="")
            canvas.create_text((x0 + x1) / 2, height - 10, text=f"{index:X}", font=("Segoe UI", 8))
        canvas.configure(scrollregion=(0, 0, width, height))

    def _update_run_state(self):
        state = "normal" if self.port is not None and self.source_image is not None and not self.busy else "disabled"
        self.run_button.configure(state=state)
        preview_state = "normal" if self.source_image is not None and not self.busy else "disabled"
        self.preview_button.configure(state=preview_state)
        self.load_button.configure(state="disabled" if self.busy else "normal")
        self.operation_box.configure(state="disabled" if self.busy else "readonly")
        self.parameter_entry.configure(state="disabled" if self.busy or self.operation_var.get().startswith(("Invert", "Auto threshold", "Box blur", "LFSR", "Pass through")) else "normal")

    def _close(self):
        if self.port is not None:
            try:
                self.port.close()
            except serial.SerialException:
                pass
        self.root.destroy()


def main():
    root = tk.Tk()
    ImageProcessorApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
