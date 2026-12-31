//! Readers for the worker's image, video and PCM pipes. A small, bounded
//! channel lets a paused clip keep its poster without decoding the whole file.
use crate::{
    backend::{Process, read_image, render_worker},
    playback,
};
use eframe::egui::{ColorImage, Context};
use layercake_engine::Waveform;
use serde_json::{Value, json};
use std::{
    io::{self, BufRead, BufReader},
    path::Path,
    process::Stdio,
    sync::mpsc::{Receiver, sync_channel},
    thread,
};

pub type Packet = (Value, Option<ColorImage>);
pub struct Decoder {
    _child: Process,
    pub rx: Receiver<io::Result<Packet>>,
}

fn waveform(mut input: impl BufRead) -> io::Result<Packet> {
    let mut wave = Waveform::new();
    loop {
        let block = playback::pcm_block(&mut input)?;
        if block.is_empty() {
            break;
        }
        wave.append(&block, 8000, 0);
    }
    let (peaks, ms) = wave.finish();
    if peaks.is_empty() {
        return Err(io::Error::other("No audio samples"));
    }
    Ok((json!({"peaks":peaks,"ms":ms}), None))
}

fn pixels(reader: &mut impl BufRead) -> io::Result<Packet> {
    let mut line = String::new();
    if reader.read_line(&mut line)? == 0 {
        return Err(io::Error::other("Media decoder stopped"));
    }
    let header: Value = serde_json::from_str(&line)?;
    let image = if header["bytes"].is_number() {
        Some(read_image(reader, &header)?)
    } else {
        None
    };
    Ok((header, image))
}

impl Decoder {
    pub fn start(path: &Path, kind: &str, ctx: Context) -> io::Result<Self> {
        let audio = kind == "audio";
        let video = kind == "video";
        let (child, mut reader) = if audio {
            playback::pcm(path, false)?
        } else {
            let mut child = Process(
                render_worker()
                    .arg(if video {
                        "--decode-video"
                    } else {
                        "--decode-image"
                    })
                    .arg(path)
                    .stdin(Stdio::null())
                    .stdout(Stdio::piped())
                    .spawn()?,
            );
            let output = child
                .0
                .stdout
                .take()
                .ok_or_else(|| io::Error::other("Missing image pipe"))?;
            (child, BufReader::new(output))
        };
        let (tx, rx) = sync_channel(2);
        thread::Builder::new()
            .name("preview-media".into())
            .spawn(move || {
                if audio {
                    let _ = tx.send(waveform(reader));
                    ctx.request_repaint();
                    return;
                }
                loop {
                    let packet = pixels(&mut reader);
                    let stop = !video || !matches!(&packet, Ok((_, Some(_))));
                    if tx.send(packet).is_err() {
                        break;
                    }
                    ctx.request_repaint();
                    if stop {
                        break;
                    }
                }
            })?;
        Ok(Self { _child: child, rx })
    }
}
