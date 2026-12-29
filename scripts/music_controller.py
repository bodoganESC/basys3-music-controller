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
        print(f"Opened {PORT} at {BAUD_RATE} baud (8N1).\n")
        time.sleep(0.5)

        

if __name__ == "__main__":
    main()