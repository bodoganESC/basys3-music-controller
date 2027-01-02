import os
import subprocess
import threading
import time
import serial

PORT = "/dev/ttyUSB1"  # Adjust if `ls /dev/ttyUSB*` shows a different port
BAUD_RATE = 9600
HEADER_BYTE = 0x24     # '$' — matches HEADER_BYTE => x"24" in top.vhd

POLL_INTERVAL = 0.25   # Seconds between playerctl MM:SS polls
SEND_INTERVAL = 0.05   # Seconds between UART frames (20 Hz -> smooth LEDs)
CAVA_CONFIG = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "basys3.conf"
)

BUTTON_COMMANDS = {
    b"P": ["playerctl", "play-pause"],
    b"+": ["playerctl", "volume", "0.05+"],
    b"-": ["playerctl", "volume", "0.05-"],
    b"B": ["playerctl", "previous"],
    b"N": ["playerctl", "next"],
}


def run_playerctl(args):
    """Run a playerctl command and return stripped stdout, or None on error."""
    try:
        result = subprocess.run(
            args,
            capture_output=True,
            text=True,
            timeout=1.0,
            check=False,
        )
        if result.returncode != 0:
            return None
        return result.stdout.strip()
    except (subprocess.SubprocessError, FileNotFoundError):
        return None


def get_display_time():
    """Return 4-char MMSS string (or status text) from playerctl."""
    raw = run_playerctl(
        ["playerctl", "metadata", "--format", "{{status}}|{{position}}"]
    )
    if not raw or "|" not in raw:
        return "----"

    status, pos_str = raw.split("|", 1)
    if status == "Stopped":
        return "StOP"

    try:
        total_seconds = int(float(pos_str) / 1_000_000)
        mins = (total_seconds // 60) % 100
        secs = total_seconds % 60
        return f"{mins:02d}{secs:02d}"
    except ValueError:
        return "----"


def build_packet(display_text, level):
    """Pack [HEADER, D3, D2, D1, D0, LEVEL] into a 6-byte frame."""
    text = f"{display_text[:4]:<4}"
    payload = text.encode("ascii", errors="replace")
    return bytes([HEADER_BYTE]) + payload + bytes([max(0, min(100, int(level)))])


class CavaReader:
    """Reads live loudness (0..100) from cava in a background thread."""

    def __init__(self, config_path):
        self.config_path = config_path
        self.level = 0
        self._stop_event = threading.Event()
        self._proc = None
        self._thread = None

    def start(self):
        self._proc = subprocess.Popen(
            ["cava", "-p", self.config_path],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
        )
        self._thread = threading.Thread(target=self._read_loop, daemon=True)
        self._thread.start()

    def _read_loop(self):
        if not self._proc or not self._proc.stdout:
            return
        for line in self._proc.stdout:
            if self._stop_event.is_set():
                break
            token = line.strip().rstrip(";")
            if not token:
                continue
            try:
                val = int(token.split(";")[0])
                self.level = max(0, min(100, val))
            except ValueError:
                pass

    def stop(self):
        self._stop_event.set()
        if self._proc and self._proc.poll() is None:
            self._proc.terminate()
            try:
                self._proc.wait(timeout=1.0)
            except subprocess.TimeoutExpired:
                self._proc.kill()


def main():
    cava = CavaReader(CAVA_CONFIG)
    try:
        cava.start()
        print("cava visualizer started.")
    except FileNotFoundError:
        print("Warning: 'cava' not found. Install with: sudo dnf install cava")
        return

    display = "----"
    last_packet = None
    last_poll = 0.0
    last_send = 0.0

    with serial.Serial(
        port=PORT,
        baudrate=BAUD_RATE,
        bytesize=serial.EIGHTBITS,
        parity=serial.PARITY_NONE,
        stopbits=serial.STOPBITS_ONE,
        timeout=0.02,
    ) as ser:
        print(f"Connected to {PORT} at {BAUD_RATE} baud. Press Ctrl+C to quit.")
        time.sleep(0.5)

        try:
            while True:
                # 1. Handle button presses from the Basys 3
                if ser.in_waiting > 0:
                    cmd_byte = ser.read(1)
                    if cmd_byte in BUTTON_COMMANDS:
                        cmd = BUTTON_COMMANDS[cmd_byte]
                        print(f"Button {cmd_byte!r} -> {' '.join(cmd)}")
                        run_playerctl(cmd)
                        last_poll = 0.0  # Refresh MM:SS immediately

                now = time.monotonic()

                # 2. Poll playerctl for MM:SS every 0.25s (keeps CPU usage low)
                if now - last_poll >= POLL_INTERVAL:
                    last_poll = now
                    display = get_display_time()

                # 3. Send 6-byte packet at ~20 Hz with live cava loudness
                if now - last_send >= SEND_INTERVAL:
                    last_send = now
                    packet = build_packet(display, cava.level)
                    if packet != last_packet:
                        ser.write(packet)
                        last_packet = packet

                time.sleep(0.005)

        except KeyboardInterrupt:
            print("\nExiting — clearing Basys 3 display...")
            ser.write(build_packet("    ", 0))
        finally:
            cava.stop()


if __name__ == "__main__":
    main()