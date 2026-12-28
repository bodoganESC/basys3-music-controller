import serial
import time

PORT = "/dev/ttyUSB1"
BAUD_RATE = 9600

TEST_BYTES = [
    (0x41, "'A' (0100_0001 -> LED6, LED0)"),
    (0x55, "0x55 (0101_0101 -> even LEDs)"),
    (0xAA, "0xAA (1010_1010 -> odd LEDs)"),
    (0xFF, "0xFF (1111_1111 -> all ON)"),
    (0x00, "0x00 (0000_0000 -> all OFF)"),
]

def main():
    with serial.Serial (
        port = PORT,
        baudrate = BAUD_RATE,
        bytesize = serial.EIGHTBITS,
        parity = serial.PARITY_NONE,
        stopbits = serial.STOPBITS_ONE,
        timeout = 1,
    ) as ser:
        print(f"Opened {PORT} at {BAUD_RATE} baud (8N1). Watch led[7:0] on the Basys 3...\n")
        time.sleep(0.5)

        for value, label in TEST_BYTES:
            ser.write(bytes([value]))
            print(f"Sent 0x{value:02X}  ->  {label}")
            input("Press Enter for next byte...")

        print("\nInteractive mode: type a single character or hex (e.g. 0x0F), or 'q' to quit.")
        while True:
            user_in = input("> ").strip()
            if user_in.lower() == "q":
                break
            if not user_in:
                continue

            if user_in.lower().startswith("0x"):
                try:
                    val = int(user_in, 16)
                    if 0 <= val <= 0xFF:
                        ser.write(bytes([val]))
                        print(f"  Sent 0x{val:02X} ({val:08b})")
                    else:
                        print("  Enter a value between 0x00 and 0xFF.")
                except ValueError:
                    print("  Invalid hex value.")
            else:
                val = ord(user_in[0])
                ser.write(bytes([val]))
                print(f"  Sent '{user_in[0]}' = 0x{val:02X} ({val:08b})")

if __name__ == "__main__":
    main()