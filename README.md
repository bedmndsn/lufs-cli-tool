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

This tool can be used **without Homebrew**. The recommended route is the no-Homebrew install script below, which ships a prebuilt binary linked against a static FFmpeg.

If you instead build it yourself with Cargo, you need a system `ffmpeg` (and `pkg-config`). On macOS that can be installed via Homebrew:

```bash
brew install ffmpeg pkg-config
```

## Installation

### No Homebrew (recommended)

Install a prebuilt binary that links a static FFmpeg — no system `ffmpeg` required:

```bash
curl -fsSL https://github.com/bedmndsn/lufs-cli-tool/releases/latest/download/install.sh | bash
```

The script downloads the prebuilt tarball matching your platform from the latest
GitHub Release, verifies its SHA-256, and installs the `lufs` binary into
`~/.local/bin`. It also adds that directory to your `PATH` in the correct
profile for your shell (`.zshrc`, `.bash_profile` on macOS, `.bashrc` on Linux,
or fish's `config.fish`), so no manual profile editing is needed. Because a
piped installer cannot change the `PATH` of the Terminal window that launched
it, the script ends by printing the one command to run once (sourcing your
profile, or simply opening a new Terminal window), after which
`lufs ~/path/to/file.wav` works by name. No sudo is required.

### From source (secondary)

Prefer building from source? Install it directly from the git repository:

```bash
cargo install --git https://github.com/bedmndsn/lufs-cli-tool
```

Or build and run locally without installing:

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
