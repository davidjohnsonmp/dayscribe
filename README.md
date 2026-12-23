# DayScribe

A native macOS desktop application for turning long recordings into timestamped transcripts and evidence-linked daily summaries.

**Target:** Apple Silicon Macs, macOS 14+, Xcode 16+, Swift 6.

## Features

- Import M4A, WAV, MP3, AAC and other macOS-supported audio formats.
- Transcribe Korean, English and code-switched recordings locally with WhisperKit / Core ML and automatic language detection.
- Use incremental audio loading, so long recordings are streamed from disk rather than loaded completely into memory.
- Persist timestamped transcript segments and a local audio library.
- Summarise in bounded transcript sections via the OpenAI Responses API, then consolidate the evidence notes into a daily timeline, decisions, action items, people/places and unresolved questions.
- Attach source timestamps to material claims.
- Export Markdown, plain text and SRT.
- Store the API key in macOS Keychain.

## Privacy and data flow

Audio transcription is performed locally. The audio recording is not uploaded. When a cloud summary is requested, transcript text is sent to the OpenAI Responses API with `store: false`. This is a request setting, not a guarantee about every form of provider-side retention or account policy. The key is stored in Keychain, not in the source tree.

Audio and transcript data are kept under `~/Library/Application Support/DayScribe/`.

## Requirements

- macOS 14 Sonoma or later; Apple Silicon recommended.
- Xcode 16 or later / Swift 6 toolchain.
- OpenAI API key for cloud summarisation only. Local transcription does not require one.

## Run

```bash
git clone https://github.com/davidjohnsonmp/dayscribe.git
cd dayscribe
swift run DayScribe
```

The first transcription downloads the multilingual WhisperKit model (approximately 626 MB). The app uses `large-v3-v20240930_626MB` and WhisperKit incremental loading to keep the memory footprint bounded during multi-hour recordings.

## Build a local app bundle

```bash
./scripts/build-app.sh
```

This creates `dist/DayScribe.app` with an ad-hoc signature for local testing. It is not Developer ID signed or notarised for distribution.

## First use

1. Import a recording.
2. Select **Transcribe on this Mac**. The initial run downloads the speech model.
3. Review timestamped transcript segments; click a timestamp to seek the audio.
4. Add an OpenAI API key in Settings.
5. Choose **Generate daily summary**. Only transcript text is sent to the cloud model.
6. Export Markdown, TXT or SRT.

## Long-recording behaviour and limitations

WhisperKit's incremental mode streams source audio from disk and uses voice-activity-aware chunking. Processing time depends on the Mac, speech density and audio conditions; a 16-hour file may take several hours. DayScribe saves the transcript after a completed transcription run, but this first version does not yet checkpoint partially decoded segments during an active run, so an interrupted transcription must be restarted.

Speaker diarisation and precise percentage progress are not yet implemented. The model identifier for cloud summarisation can be changed in Settings; API usage is billed separately from a ChatGPT subscription.

## Development

```bash
swift test
swift build -c release
```

See `LICENSE` for the MIT licence.
