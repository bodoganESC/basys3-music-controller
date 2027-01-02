# basys3-music-controller

University project for Electronica Digitala class.
Use the Digilent Basys 3 FPGA Dev Board as a very basic hardware music controller for Linux media playback that displays track time through the built-in 7-segment display and an audio visualiser on the row of 16 LEDs.

https://github.com/user-attachments/assets/8fa2a42b-6f3f-4f54-a44b-9b962cb3550e

---

## What It Does
 - Playback control: play/pause, previous/next track and volume control through the 5 directional buttons on the board.
 - Live MM:SS track timer on the 7-seg display (max is 99:59)
 - 16-LED audio visualiser driven by cava
 - Linux integration via playerctl

| Button                       | Description                                       |
|:----------------------------:| ------------------------------------------------- |
| **`btnC / center`**          | Command the player to play/pause.                 |
| **`btnL / left`**            | Command the player to skip to the previous track. |
| **`btnR / right`**           | Command the player to skip to the next track.     |
| **`btnU / up`**              | Command the player to increment the volume by 5.  |
| **`btnD / down`**            | Command the player to decrement the volume by 5.  |
| **`switch 0 / right-most`**  | Disable the music controller.                     |

## Installation
### FPGA Setup
  1. Create the project in Vivado for `xc7a35tcpg236-1` or your respective board model / add the VHDL sources and `constraints/basys3.xdc`
  2. Run Synthesis, Implementation and Generate Bitstream.
  3. Connect the Basys 3 via USB and program `top.bit` in Hardware Manager.

### Run these commands:
Debian/Ubuntu:
```bash
sudo apt install playerctl cava python3-serial
# Alternatively pyserial if the above doesn't work
```
Fedora:
```bash
sudo dnf install playerctl cava python3-pyserial
# Alternatively pip install pyserial if the above doesn't work
```
### Start the controller
```bash
# Check your serial port if needed: ls /dev/ttyUSB*
python3 scripts/music_controller.py
```
If the port your Basys 3 is different than the one in the script, modify line 7 in `music_controller.py`.
If the script does not work the user may need to be in the dialout group for it to work.

## System Architecture

```mermaid
flowchart LR
    subgraph Linux Host
        SP[Media Player<br/>eg. Spotify]
        CV[cava<br/>Audio Visualizer]
        PY[music_controller.py<br/>playerctl + pyserial]
    end

    subgraph Basys 3 FPGA
        RX[UART RX<br/>9600 baud + 2-FF Sync]
        PP[Packet Parser<br/>6-Byte Frame]
        SEG[7-Segment Controller<br/>MM:SS Display]
        LED[16-LED Visualizer<br/>Volume / Level Bar]
        BTN[Buttons<br/>Debounce + Edge Detect]
        TX[UART TX]
    end

    SP -->|MPRIS / playerctl| PY
    CV -->|raw FIFO / stdout| PY
    PY -->|"6-byte packet<br/>($, D3, D2, D1, D0, VOL)"| RX
    RX --> PP
    PP --> SEG
    PP --> LED
    BTN -->|command byte| TX
    TX -->|"/dev/ttyUSB1"| PY
    PY -->|playerctl commands| SP
```

## Limitations
 - Packet header being 0x24 ($) is also a valid volume level (36), meaning it could act as a false start byte when receiving mid-late package. Could be fixed by making 36 not a valid volume level or by changing the packet header, with caution that it is not also a valid letter in case of wanting to implement scrolling text on the 7-segment display.
 - No error handling or receive error checking, fixable using a checksum byte at the end of the package.
 - Switch 0 is not synchronised, which could cause metastability errors. Easily fixed by flipping the switch twice again.
 - Blank display after reset.
 - The debouncer samples all buttons every 10 ms, so long or badly timed bounce could register a press twice.
 - The timer shows only minutes and seconds and wraps after 99:59. Fixable by adding a check in the python script to make the time scrolling.
 - The serial port is hardcoded, and the host script supports only Linux.
