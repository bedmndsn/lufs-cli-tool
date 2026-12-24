use anyhow::{Context, Result};
use clap::Parser;
use ebur128::{EbuR128, Mode};
use ffmpeg_next as ffmpeg;
use ffmpeg_next::format::sample::Type as SampleType;
use ffmpeg_next::format::Sample;
use rayon::prelude::*;
use std::path::PathBuf;

#[derive(Parser, Debug)]
#[command(author, version, about, long_about = None)]
struct Args {
    /// List of audio files to process
    #[arg(required = true)]
    files: Vec<PathBuf>,
}

struct LufsResult {
    file: PathBuf,
    integrated: f64,
    range: f64,
    true_peak: f64,
    momentary_max: f64,
    shortterm_max: f64,
    error: Option<String>,
}

fn process_file(path: &PathBuf) -> LufsResult {
    match process_file_inner(path) {
        Ok((integrated, range, true_peak, momentary_max, shortterm_max)) => LufsResult {
            file: path.clone(),
            integrated,
            range,
            true_peak,
            momentary_max,
            shortterm_max,
            error: None,
        },
        Err(e) => LufsResult {
            file: path.clone(),
            integrated: 0.0,
            range: 0.0,
            true_peak: 0.0,
            momentary_max: 0.0,
            shortterm_max: 0.0,
            error: Some(format!("{:#}", e)),
        },
    }
}

fn process_file_inner(path: &PathBuf) -> Result<(f64, f64, f64, f64, f64)> {
    let mut ictx = ffmpeg::format::input(path).context("format::input failed")?;
    let input_stream = ictx
        .streams()
        .best(ffmpeg::media::Type::Audio)
        .context("Could not find audio stream")?;
    let stream_index = input_stream.index();

    let context = ffmpeg::codec::context::Context::from_parameters(input_stream.parameters())
        .context("Context::from_parameters failed")?;
    let mut decoder = context.decoder().audio().context("decoder().audio() failed")?;

    let channels = decoder.channels() as u32;
    let sample_rate = decoder.rate() as u32;

    let mut in_layout = decoder.channel_layout();
    if in_layout.is_empty() {
        in_layout = ffmpeg::channel_layout::ChannelLayout::default(channels as i32);
    }
    let out_layout = in_layout;

    let mut ebu = EbuR128::new(channels, sample_rate, Mode::I | Mode::LRA | Mode::TRUE_PEAK | Mode::M | Mode::S)
        .context("EbuR128::new failed")?;

    let mut momentary_max = -f64::INFINITY;
    let mut shortterm_max = -f64::INFINITY;

    let mut resampler = ffmpeg::software::resampling::context::Context::get(
        decoder.format(),
        in_layout,
        decoder.rate(),
        Sample::F64(SampleType::Packed),
        out_layout,
        decoder.rate(),
    ).context("resampler context get failed")?;

    let mut receive_and_process = |decoder: &mut ffmpeg::decoder::Audio, ebu: &mut EbuR128| -> Result<()> {
        let mut decoded = ffmpeg::frame::Audio::empty();
        while decoder.receive_frame(&mut decoded).is_ok() {
            let mut frame_layout = decoded.channel_layout();
            if frame_layout.is_empty() {
                frame_layout = ffmpeg::channel_layout::ChannelLayout::default(decoded.channels() as i32);
                decoded.set_channel_layout(frame_layout);
            }

            let mut resampled = ffmpeg::frame::Audio::empty();
            resampled.set_channel_layout(out_layout);
            resampled.set_rate(decoder.rate());
            resampled.set_format(Sample::F64(SampleType::Packed));

            if let Err(e) = resampler.run(&decoded, &mut resampled) {
                // If input changed, try recreating the resampler
                if let ffmpeg::Error::InputChanged = e {
                    resampler = ffmpeg::software::resampling::context::Context::get(
                        decoded.format(),
                        frame_layout,
                        decoded.rate(),
                        Sample::F64(SampleType::Packed),
                        out_layout,
                        decoder.rate(),
                    ).context("resampler context get failed on InputChanged")?;
                    resampler.run(&decoded, &mut resampled).context("resampler.run failed after InputChanged")?;
                } else {
                    return Err(e).context("resampler.run failed");
                }
            }
            
            let data = resampled.data(0);
            let samples: &[f64] = unsafe {
                std::slice::from_raw_parts(
                    data.as_ptr() as *const f64,
                    data.len() / std::mem::size_of::<f64>(),
                )
            };
            ebu.add_frames_f64(samples).context("ebu.add_frames_f64 failed")?;

            if let Ok(m) = ebu.loudness_momentary() {
                if m > momentary_max { momentary_max = m; }
            }
            if let Ok(s) = ebu.loudness_shortterm() {
                if s > shortterm_max { shortterm_max = s; }
            }
        }
        Ok(())
    };

    for (stream, packet) in ictx.packets() {
        if stream.index() == stream_index {
            decoder.send_packet(&packet).context("decoder.send_packet failed")?;
            receive_and_process(&mut decoder, &mut ebu)?;
        }
    }
    decoder.send_eof().context("decoder.send_eof failed")?;
    receive_and_process(&mut decoder, &mut ebu)?;

    let integrated = ebu.loudness_global().context("loudness_global failed")?;
    let range = ebu.loudness_range().context("loudness_range failed")?;
    
    let mut max_true_peak = 0.0;
    for i in 0..channels {
        let tp = ebu.true_peak(i).context("true_peak failed")?;
        if tp > max_true_peak {
            max_true_peak = tp;
        }
    }
    
    Ok((integrated, range, max_true_peak, momentary_max, shortterm_max))
}

fn main() {
    ffmpeg::init().unwrap();
    ffmpeg::util::log::set_level(ffmpeg::util::log::level::Level::Quiet);
    let args = Args::parse();

    let results: Vec<LufsResult> = args.files.par_iter().map(|f| process_file(f)).collect();

    for res in results {
        if let Some(err) = res.error {
            println!("{}: Error - {}", res.file.display(), err);
        } else {
            let dbtp = if res.true_peak > 0.0 {
                20.0 * res.true_peak.log10()
            } else {
                -f64::INFINITY
            };
            
            println!("{}:", res.file.display());
            println!("  Integrated:    {:.2} LUFS", res.integrated);
            println!("  Momentary Max: {:.2} LUFS", res.momentary_max);
            println!("  Short Term Max:{:.2} LUFS", res.shortterm_max);
            println!("  Range:         {:.2} LU", res.range);
            println!("  True Peak:     {:.2} dBTP", dbtp);
        }
    }
}
