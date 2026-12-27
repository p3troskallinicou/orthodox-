# Athos Audio delivery

Version 1.0 build 6 supports streaming and user-initiated downloads. Open **Athos Audio → Θέματα**, select a topic, and tap the download arrow beside a recording. After the checkmark appears, open **Λήψεις** to play or remove it. The native player prefers a saved file and can continue with the screen locked. YouTube videos remain online only.

The app ships 225 Sanity records in `athos-audio.json`. As of 20 December 2026, all 224 active remote URLs returned recognizable audio headers. This check sampled the start of each stream. It cannot establish that each full recording plays to the end. [Speaker credits and portraits](athos-speakers.md) are matched by recording. The separate 1,850-entry archive manifest does not add unavailable entries to the list.

Both the M4A enclosure and [the publisher’s MP3 for Ου φονεύσεις](https://sofiaorthi.wordpress.com/2021/02/12/6191-el-you-shall-not-kill/) returned HTTP 404. The stream resolver excludes those URLs, including from old notes. A working replacement URL can be supplied for `homily.PAML1022-004`. The local `Athos6191.mp3` file is outside Copy Bundle Resources.

Run `python3 Scripts/test-athos-audio.py` on macOS to test the catalogue, offline persistence and deletion. Run `python3 Scripts/test-athos-playback-failure.py` for load failure, retry, interruptions and queue handling.

## Optional future hosting

To publish the audio, upload the MP3 files without changing their filenames to an HTTPS object storage or CDN directory. Set `HomilyArchiveBaseURL` in the application Info.plist to preserve the corrected titles. For a new archive, the manifest generator also accepts a public directory URL.

```sh
python3 Scripts/build-homily-catalog.py \
  /path/to/omilies.pdf \
  "/path/to/32GB 1850-2022" \
  Klimax/homily-archive.json \
  --audio-base-url "https://audio.example.org/homilies/"
```

The Info.plist value overrides the URL stored in the JSON. Review regenerated titles with `Scripts/audit-homily-titles.py` before replacing an existing manifest.

Confirm permission for hosting or bundling separately before distributing any additional copies.
