# Edge CNN Coprocessor

A SystemVerilog experiment in running quantized CNN arithmetic on a small FPGA beside a microcontroller. Four MACs compute the first 1×1 pointwise layer of MobileNet Visual Wake Words. The integrated controller loads the weights, accepts pixel tiles, sequences the MACs, and returns requantized INT8 results over a byte-wide ready/valid interface.

**Result.** All 36,864 outputs matched the published model on one saved webcam frame. Substituting the simulator output into the remaining software layers preserved the final integer scores [10, −10]. The integrated layer took 147,728 simulated cycles with an always-ready host. Vivado reported 2,400 Artix-7 LUTs. Board testing is planned.

## Experiment recording

| Hand detected, around 19.7 s | Hand absent, around 14.1 s |
|---|---|
| ![Detected palm with the app's green box](media/hand-present.png) | ![No hand in the webcam view](media/hand-absent.png) |

[Watch the five-second transition from the original recording](media/hand-demo.mp4). The live labels come from two desktop models. The thumbnail identifies the sampled frame used by the separate Vivado replay. Its counters cover the person network's first pointwise layer. Palm detection uses the host throughout. The panels can legitimately show different moments.

## Architecture

> “The goal was to run whole inference models in the TPU” — Jouppi et al., *In-Datacenter Performance Analysis of a Tensor Processing Unit*, §2. [Paper and original Figure 1](https://arxiv.org/pdf/1704.04760#page=3)

![Simplified redraw of TPU v1 inference datapath](media/tpu-v1.png)

TPU v1's host issues commands to a coprocessor. A weight FIFO supplies a 256×256 matrix unit, while a unified buffer supplies activations. Weights stay in the array during reuse. Partial sums feed a separate accumulator store. The activation unit transforms the accumulated values and returns results to the buffer.

![Integrated FPGA block diagram](media/labelled.png)

Our integrated array holds **output sums** in four 32-bit MAC registers. Activations travel right and weights travel down. The weights for the whole layer occupy 128 bytes; a 16-byte input tile holds two pixels with eight channels each. These small local arrays serve different roles from Google's large unified buffer and weight FIFO. A separate weight-stationary experiment tested the TPU-style alternative below.

**Follow one tile.** CONFIG accepts the weights. PARAM accepts 16 bias/multiplier/shift records. INPUTS accepts two pixels. COMPUTE starts the four MACs on staggered cycles and accumulates eight products per output. OUTPUTS multiplexes the sums through a shared scaler, rounds and clamps to INT8, then waits for the host to acknowledge each byte. A two-channel group takes ten compute clocks; the same pixels are reused across eight groups.

[Elaborated RTL schematic from Vivado](reports/elaborated_design.pdf) · [Synthesized schematic](reports/vivado_schematic.pdf) · [Controller](rtl/pointwise.v) · [MAC](rtl/mac_lane.v)

![First tile multiplication and accumulation waveform](media/mac-waveform.png)

The recording shows the dashboard. This graph is a separate replay of the saved verification vectors using the same RTL. At cycle 291 lane zero multiplies 17 by −39 to produce −663. The registered sum reflects that update at the next sample. Initial unknown accumulator values are shown as gaps. [Cycle samples](reports/trace.csv)

## Dataflow benchmarks

Fixed workload throughout: 48×48 pixels, 8 input channels, 16 output channels, 294,912 MACs. Each design produced the same 36,864 reference bytes. These are compute clocks with operands available on demand.

| Architecture and schedule | MACs | Layer cycles |
|---|---:|---:|
| Conventional serial MAC | 1 | 294,912 |
| Conventional broadcast, two output channels | 2 | 147,456 |
| 1×2 systolic row, drained after each pair | 2 | 165,888 |
| 2×2 output-stationary, drained after each tile | 4 | 92,160 |
| 2×2 output-stationary, overlapped tiles | 4 | **73,730** |
| 2×2 weight-stationary, 32-pixel tiles | 4 | 80,640 |

![Comparison of measured array cycles](media/grid_comparison.png)

Overlapping output-stationary tiles saved 20% against draining the same grid. The weight-stationary schedule reduced weight bytes delivered to the array from 147,456 to 9,216, a 16× reduction. It used 256 bytes of partial-sum storage and made 110,592 reads plus 110,592 writes of 32-bit partial sums. Those are local array traffic figures; caching changes host traffic.

### What did buffering and accumulation buy?

The integrated design loaded each weight **once per layer** from the host and reused each activation tile across output channels. The accumulator already existed in the MAC-only experiment. Integration added explicit control, storage, backpressure and output scaling. There was no controlled accumulator-only or buffer-only speedup measurement.

| Integrated ready/valid host model | Input bytes | Output bytes | Cycles from first configuration byte through final output |
|---|---:|---:|---:|
| One transfer opportunity every clock | 18,704 | 36,864 | 147,728 |
| One opportunity every eighth clock | 18,704 | 36,864 | 518,265 |

The fast run comprises 272 configuration clocks, 18,432 activation clocks, 92,160 compute clocks and 36,864 output clocks. The 73,730-cycle row above uses a different, overlapped compute-only schedule. Transfer windows model a host cadence; they exclude physical SPI framing and MCU firmware.

![Integration cycle and synthesis breakdown](media/performance.png)

Artix-7 XC7A35T, Vivado 2025.2, out-of-context synthesis with DSP inference disabled: **2,400 slice LUTs, 186 flip-flops, zero DSP and zero block-RAM tiles**. Vivado attributed 1,359 LUTs to the shared output scaler. This is an area estimate for the integrated layer. Hardware clock, power and full-network FPGA throughput are unmeasured. [Utilization](reports/utilization.rpt) · [Hierarchy](reports/hierarchy.rpt)

## Person and hand model benchmarks

Both host models used the same recorded camera scene, single-thread LiteRT reference kernels, one warm-up and 20 timed invocations. Preprocessing, camera capture and drawing were outside the timer. These measurements describe desktop CPU inference. The live dashboard can use optimized kernels for palm detection.

| | Visual Wake Words person classifier | MediaPipe Palm Detection Lite |
|---|---:|---:|
| Input / model bytes | 96×96 RGB INT8 / 333,288 | 192×192 RGB float input / 1,985,440 |
| Convolution and dense kernel weights | 208,112 | 951,264 |
| Convolution and dense MACs per frame | 7,489,664 | 283,170,816 |
| Host median / p95 | 13.70 / 16.58 ms | 412.00 / 443.55 ms |
| RTL coverage | First pointwise layer | No operators verified in RTL |

The earlier saved-frame float/INT8 person comparison measured 9.97/12.68 ms median over ten warm reference invocations. It used a separate frame and run. Neither benchmark measures detection accuracy. [Run metadata and model hashes](reports/host.json) · [MLCommons weights](https://github.com/mlcommons/tiny/tree/master/benchmark/training/visual_wake_words/trained_models) · [Google palm model](https://storage.googleapis.com/mediapipe-assets/palm_detection_lite.tflite)

## Reproduce

Run from the repository root in a Vivado 2025.2 command shell. The fixed-vector RTL test requires no camera, Python or model download.

~~~powershell
vivado -mode batch -source build.tcl
vivado -mode batch -source sim_files.tcl
cd sim
xvlog -sv ../rtl/mac_lane.v ../rtl/requant.v ../rtl/pointwise.v integration.sv
xelab integration -s integration
xsim integration -runall
xsim integration -testplusarg SLOW -runall
~~~

For the live Windows demo, install Python packages numpy, ai-edge-litert and opencv-python, with tkinter available. Put the official INT8 person model in models/model.tflite and Palm Lite in models/palm_detection_lite.tflite. Run **live/launch.ps1** from a shell with Vivado on PATH. The waveform button opens the last verified MAC replay. To repeat the host benchmark, run **python tools/model_benchmark.py models** from the repository root.

## Hardware validation plan

1. **Shrike Lite first.** Map the complete controller and array to its Renesas SLG47910. The target has 1,120 LUTs and 4 KiB block RAM. The onboard RP2040 can stage data in its 264 KiB SRAM while weights stay in external flash. Try a multi-cycle scaler first, then fewer physical MACs if needed. Artix LUT counts do not establish Renesas fit. [Shrike Lite board](https://docs.zephyrproject.org/latest/boards/vicharak/shrike_lite/doc/index.html)
2. **Tang Nano 9K comparison.** Use the same vectors, framing and host cadence on the Gowin target. Compare LUT-only and multiplier-enabled builds, post-route frequency, layer latency and link traffic. State the device and synthesis settings beside each resource count. [Sipeed board documentation](https://wiki.sipeed.com/hardware/en/tang/Tang-Nano-9K/Nano-9K.html)
3. **Measure the PCB use case.** Compare MCU-only and MCU-plus-FPGA on the same complete model after adding shape descriptors and the remaining operators. Record peak SRAM, end-to-end latency, sustained decisions per second and energy per frame.

