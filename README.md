# LUFS CLI Tool

A blazing-fast, offline command-line tool written in Rust for analyzing the loudness of audio and video files. 

It decodes almost any media format using `ffmpeg-next`, calculates loudness metrics using the `ebur128` crate, and fully parallelizes analysis across all your CPU cores when processing multiple files.

## Features

- **Format Support:** Uses `ffmpeg` under the hood, meaning it can ingest virtually any audio or video file format.
- **Speed:** Completely offline processing. Capable of analyzing files hundreds of times faster than real-time playback.
- **Multithreading:** Effortlessly parallelizes the workload across all CPU cores when handed multiple files.
- **Accurate Metrics:** Outputs the following measurements according to the EBU R128 standard:
  - Integrated Loudness (LUFS)
  - Momentary Max Loudness (LUFS, 400ms window)
  - Short Term Max Loudness (LUFS, 3s window)
  - Loudness Range (LU)
  - True Peak (dBTP)

## Prerequisites

You must have `ffmpeg` installed on your system for this tool to compile and run. On macOS, this can be installed via Homebrew:

```bash
brew install ffmpeg pkg-config
```

## Installation

Instead of running through Cargo every time, you can install the tool globally on your system. This allows you to use the short `lufs` command anywhere in your terminal.

```bash
cargo install --path .
```

*Note: Ensure your `~/.cargo/bin` directory is in your system's `PATH`.*

## Usage

Once installed, simply use the `lufs` command followed by the files you want to analyze.

### Basic Usage

**Analyze a single file:**
```bash
lufs path/to/audio.wav
```

**Analyze multiple files at once (processes in parallel):**
```bash
lufs path/to/song1.mp3 path/to/song2.flac path/to/video.mp4
```

### Example Output

```
/path/to/your/audio.wav:
  Integrated:    -7.73 LUFS
  Momentary Max: -5.55 LUFS
  Short Term Max:-6.19 LUFS
  Range:         3.13 LU
  True Peak:     -0.07 dBTP
```

### CLI Help

To see the built-in help and available options:

```bash
lufs --help
```
