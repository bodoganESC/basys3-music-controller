import serial
import time

PORT = "/dev/ttyUSB1"
BAUD_RATE = 9600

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

        ser.write(bytes([0x24, ord('1'), ord('2'), ord('3'), ord('4'), 50]))
        input("Press Enter for next byte...")

if __name__ == "__main__":
    main()