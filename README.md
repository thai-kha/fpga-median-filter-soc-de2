# 🔲 SoC Median Filter on FPGA — DE2 (Cyclone II)

A complete **System-on-Chip** implementation of a hardware-accelerated **3×3 Median Filter** for grayscale image processing, built on the **Altera DE2 development board** (Cyclone II EP2C35F672C6).

The system combines a **Nios II soft-core CPU**, custom **Avalon-MM peripherals**, and a **pipelined median filter IP core** to denoise images using a sorting-network-based architecture — all synthesized in pure FPGA fabric.

---

## 📐 System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        FPGA (Cyclone II)                        │
│                                                                 │
│  ┌──────────┐    ┌──────────────────┐    ┌──────────────────┐   │
│  │ Nios II  │◄──►│  Avalon-MM Bus   │◄──►│  SRAM Controller │──►│ External
│  │   CPU    │    │  (Qsys Intercon) │    │   (Custom IP)    │   │  SRAM
│  └──────────┘    └────────┬─────────┘    └──────────────────┘   │
│       ▲                   │                                     │
│       │            ┌──────┴──────┐                              │
│  ┌────┴─────┐      │   Median    │                              │
│  │JTAG UART │      │   Avalon    │                              │
│  │(Console) │      │  Wrapper    │                              │
│  └────┬─────┘      └──────┬──────┘                              │
│       │                   │                                     │
└───────┼───────────────────┼─────────────────────────────────────┘
        │            ┌──────┴──────┐
     PC/Host         │ Median Core │
                     │ ┌─────────┐ │
                     │ │Sliding  │ │
                     │ │Window   │ │
                     │ │3×3      │ │
                     │ └────┬────┘ │
                     │ ┌────┴────┐ │
                     │ │  Sort   │ │
                     │ │Network  │ │
                     │ │(9-elem) │ │
                     │ └─────────┘ │
                     └─────────────┘
```

### Data Flow

1. **PC** converts image to grayscale hex stream → sends via **JTAG UART**
2. **Nios II** stores image pixels in **external SRAM**
3. **Nios II** streams pixels into the **Median Filter IP** (hardware accelerator)
4. **Median Core** processes pixels through a pipelined sliding window + sorting network
5. Filtered pixels are buffered in an **output FIFO**
6. **Nios II** reads results and prints hex back to **PC** via UART
7. **Python script** on PC reconstructs the denoised PNG image

---

## 🔧 Key Features

- **Pipelined sorting network** — 9-element odd-even sort, fully pipelined for 1 pixel/clock throughput
- **Streaming architecture** — Line buffers + sliding window process pixels in raster-scan order
- **Avalon-MM interface** — CPU controls the accelerator via simple register reads/writes
- **Low resource usage** — Only 8% of Cyclone II logic elements
- **Complete toolchain** — Python GUI scripts for input preparation and output reconstruction

---

## 📊 FPGA Resource Utilization

| Resource | Used | Available | Utilization |
|---|---:|---:|---:|
| Logic Elements | 2,788 | 33,216 | 8% |
| Combinational Functions | 2,506 | 33,216 | 8% |
| Dedicated Registers | 1,877 | 33,216 | 6% |
| Pins | 44 | 475 | 9% |
| Memory Bits | 36,352 | 483,840 | 8% |
| Embedded Multipliers | 0 | 70 | 0% |
| PLLs | 0 | 4 | 0% |

<!-- 
TODO: Chèn ảnh screenshot kết quả tài nguyên từ Quartus vào đây
![FPGA Resource Utilization](docs/fpga_resources.png)
-->

### Timing

| Analysis | Clock | Slack |
|---|---|---:|
| Slow Model Setup | CLOCK_50 (50 MHz) | +9.934 ns |
| Slow Model Hold | CLOCK_50 (50 MHz) | +0.391 ns |

All timing constraints met with positive slack at 50 MHz.

---

## 🖼️ Results

### Salt-and-Pepper Noise Removal

| Original (Noisy) | Filtered (Median 3×3) |
|---|---|
| ![Noisy](images/baitap1_nhieu.jpg) | ![Filtered](images/baitap1_result.png) |

### More Test Results

| Input | Output |
|---|---|
| ![Test 3](images/test3.jpg) | ![Result 3](images/test3_result.png) |
| ![Test 4](images/test4.jpg) | ![Result 4](images/test4_result.png) |
| ![Test 5](images/test5.jpg) | ![Result 5](images/test5_result.png) |

<!-- 
TODO: Chèn thêm ảnh kết quả nếu cần
| ![Input](images/your_image.jpg) | ![Output](images/your_result.png) |
-->

---

## 📁 Project Structure

```
├── DE2_SRAM_Top.v              # FPGA top-level module
├── Median.v                    # Median IP outer wrapper
├── median_avalon_wrapper.v     # Avalon-MM slave interface
├── median_core.v               # Core: controller + datapath
├── median_controller.v         # FSM controlling pixel flow
├── median_datapath.v           # Sliding window → sort network
├── sliding_window.v            # 3×3 window from raster stream
├── line_buffer.v               # 2-line pixel buffer
├── sort_network.v              # 9-element pipelined odd-even sort
├── compare_swap.v              # Basic comparator unit
├── SRAM_controller.v           # Avalon slave for external SRAM
│
├── Median.qpf                  # Quartus Project File
├── Median.qsf                  # Quartus Settings (pin assignments)
├── Median.sdc                  # Timing constraints
├── system.qsys                 # Qsys SoC configuration
├── median_avalon_wrapper_hw.tcl  # IP-XACT for Median IP
├── sram_controller_hw.tcl      # IP-XACT for SRAM controller
│
├── software/
│   ├── Median/
│   │   ├── source.c            # Nios II C application
│   │   └── create-this-app     # App creation script
│   └── Median_bsp/
│       ├── create-this-bsp     # BSP creation script
│       └── settings.bsp        # BSP configuration
│
├── scripts/
│   ├── prepare_input_gui.py    # Convert image → hex stream
│   ├── rebuild_output_gui.py   # Reconstruct image from hex
│   ├── run_nios_image_flow.py  # End-to-end automation
│   └── ...
│
├── tb_median.v                 # Main testbench
├── tools/
│   ├── tb_core_count.v         # Core output count test
│   └── tb_wrapper_read.v       # Wrapper read test
│
├── images/                     # Test images & results
└── outputs/                    # Filtered output images
```

---

## 🚀 Getting Started

### Prerequisites

- **Quartus II 13.0 SP1** (Web Edition or higher)
- **Nios II Software Build Tools** (included with Quartus)
- **Python 3.x** with `Pillow` (PIL) for image scripts
- **Altera DE2 Board** (Cyclone II EP2C35F672C6)

### Build Steps

#### 1. Generate Qsys System

```
Open system.qsys in Qsys → Generate HDL
```

#### 2. Compile in Quartus

```
Processing → Start Compilation
```

This produces `output_files/Median.sof`.

#### 3. Build Nios II Software

```bash
# In Nios II Command Shell:
cd software/Median_bsp
./create-this-bsp

cd ../Median
./create-this-app
make
```

This produces `software/Median/Median.elf`.

#### 4. Program FPGA

```
Tools → Programmer → Load Median.sof → Start
```

#### 5. Run the Application

```bash
# Prepare input image
python scripts/prepare_input_gui.py

# Run Median.elf on Nios II hardware (via Eclipse or nios2-terminal)
# Paste hex stream into Nios II console
# Copy output hex

# Reconstruct filtered image
python scripts/rebuild_output_gui.py
```

---

## 📝 Register Map (Median IP)

| Register | Offset | Write | Read |
|---|---:|---|---|
| DIM | 0 | `{height[10:0], width[10:0]}` | Current width/height |
| PIXEL | 1 | Input pixel [7:0] | `{count, overflow, valid, pixel[7:0]}` |
| STATUS | 2 | Bit 0 = start | `{overflow, in_ready, done}` |

---

## 🎓 About

This project demonstrates a complete SoC design flow on FPGA:
- Hardware/Software co-design
- Custom Avalon-MM peripheral development
- Pipelined image processing in hardware
- CPU-accelerator interaction via memory-mapped registers

**Target Board:** Altera DE2 (Cyclone II EP2C35F672C6)  
**Clock:** 50 MHz  
**Toolchain:** Quartus II 13.0 SP1 + Nios II SBT

---

## 📄 License

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.
