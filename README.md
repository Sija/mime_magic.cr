# mime_magic [![CI](https://github.com/Sija/mime_magic.cr/actions/workflows/ci.yml/badge.svg)](https://github.com/Sija/mime_magic.cr/actions/workflows/ci.yml) [![Releases](https://img.shields.io/github/release/Sija/mime_magic.cr.svg)](https://github.com/Sija/mime_magic.cr/releases) [![License](https://img.shields.io/github/license/Sija/mime_magic.cr.svg)](https://github.com/Sija/mime_magic.cr/blob/master/LICENSE)

Tells the mime type of the files by the leading bytes of their data (aka magic numbers): the media files (i.e. the photos and videos taken by the cameras, including the raw ones), as well as the archives, disk images, documents (i.e. PDF, OpenDocument or MS Office), fonts, executables and bytecode, data and model formats (i.e. Parquet, GGUF or safetensors), captures and logs, markup and text formats, ~430 mime types in all. The more of the data it's given, the more accurate it is: the magic numbers tell the most of the formats within the first 16 bytes, while telling the others apart takes the structures following them (i.e. the entries of ZIP, telling OOXML or APK apart).

## Installation

1. Add the dependency to your `shard.yml`:

   ```yaml
   dependencies:
     mime_magic:
       github: Sija/mime_magic.cr
   ```

2. Run `shards install`

## Usage

```crystal
require "mime_magic"

# by the leading bytes of the data (as many of them as given)
MimeMagic.from_data?(Bytes[0xFF, 0xD8, 0xFF, 0xE0])         # => "image/jpeg"
MimeMagic.from_data?("\0\0\0\x18ftypheic\0\0\0\0".to_slice) # => "image/heic"

# ...or read from an `IO` (consuming up to `MimeMagic::HEADER_BYTESIZE` bytes)
File.open("IMG_0001.CR2") do |file|
  MimeMagic.from_data?(file) # => "image/x-canon-cr2"
end

# ...reading up to the given limit (at least `MimeMagic::MIN_HEADER_BYTESIZE`,
# raising `ArgumentError` otherwise)
File.open("song.flac") do |file|
  MimeMagic.from_data?(file, limit: 64 * 1024) # => "audio/flac", past its ID3 tag
end
```

## Precision

The more of the data is given, the more precise the mime type told is. Given fewer bytes, it's either left untold (`nil`), or told as the more generic type of the format (i.e. `application/zip` for a DOCX, `image/tiff` for a NEF, or `application/xml` for an SVG), never as an unrelated one — except for the two formats best guessed when the bytes telling them apart lie past the data: the audio led by an ID3 tag, told as MP3 (by far the most common), and the `MZ` executables, told as PE.

- **16 bytes** are enough for the formats told by their magic numbers alone (i.e. JPEG, PNG, GIF, PDF, gzip, MP4).
- **Up to 512 bytes** are needed for the ones told by the fields following them (i.e. the shebang line of the scripts, the `ustar` magic of tar at the offset 257, the PE header of the Windows executables).
- **4096 bytes** (the default for an `IO`) tell the containers apart by their contents (i.e. the entries of ZIP, the directory of the OLE compound files, the root element of XML), in all but a few cases.
- **More than that** is needed only when these lie further (i.e. FLAC preceded by an ID3 tag with the cover art, the root element of XML following a long comment, an APK with its manifest following a larger entry, or a Wallet pass with its `pass.json` following the images), and for the ISO 9660 images, telling them by the volume descriptor following their system area (32 KiB long).

How much of the files were told as with all of their data, by the number of their leading bytes given (measured on ~5,800 files of ~120 types):

| Bytes given | The same type | A more generic one | Untold |
| ----------: | ------------: | -----------------: | -----: |
|          16 |         93.2% |               2.4% |   4.4% |
|          32 |         96.4% |               2.2% |   1.4% |
|          64 |         98.8% |               0.6% |   0.6% |
|         256 |         99.4% |               0.5% |   0.1% |
|        1024 |         99.8% |               0.2% |      – |
|        4096 |         99.9% |               0.1% |      – |

The more generic ones include the 5 FLAC files led by an ID3 tag longer than the bytes given, best guessed as MP3.

## Reliability

- **No false detections on text:** starting at each of ~2.7 million lines of real text files (word lists, man pages, source code and docs), none is told as a binary format, the magic numbers found within the text (i.e. `MZ` of `MZ is ...`, or `ustar` of `mustard`) being checked along with the rest of the header.
- **Few false detections in binary data:** starting at ~575,000 random offsets within real binary files (media, images, libraries, fonts, databases and archives), the signatures matching there now and then are checked along with the rest of their header (i.e. MP3 by the frame following the leading one), the shortest ones (the frame syncs of MP3 and AAC) still matching the audio samples rarely, at ~0.01% of the offsets.
- **Never raises:** whatever the data, `.from_data?` returns a mime type or `nil` (fuzzed with ~2 million truncated and mutated headers of real files).
- **Checked on real files:** besides the specs (exercising each of the signatures), on ~8,100 files of the system, documents and media, the test files of libmagic, and the ones written by the tools of the formats (i.e. `xz`, `msgfmt`, `luac`, `erlc`, `tshark` or Python's `zipfile`).

## Comparison with libmagic

How `mime_magic` compares with [libmagic](https://www.darwinsys.com/file/) (as of `file` 5.48, i.e. `file --mime-type`):

|                          | mime_magic                                                                 | libmagic                                                                       |
| ------------------------ | -------------------------------------------------------------------------- | ------------------------------------------------------------------------------ |
| Implementation           | Crystal, with no dependencies but its standard library (and the zlib it links to) | C library, with a compiled magic database (`magic.mgc`)                        |
| Data looked at           | As much as given (by default, 4096 bytes read from an `IO`)                | Up to 7 MiB, and the file itself (i.e. empty files, directories, symlinks)     |
| Scope                    | ~430 mime types: media, archives, documents, fonts, executables and alike | ~900 mime types, and thousands of formats described without one               |
| Unknown data             | `nil`                                                                      | `application/octet-stream`                                                     |
| Plain text               | Not detected, apart from markup, scripts (by their shebang) and some line-based formats (i.e. vCard, iCalendar, M3U, SRT, WebVTT, e-mails, diffs, man pages) | Detected heuristically (`text/plain`, JSON, CSV, source code and alike), along with the charset |
| Compressed data          | Not looked into (apart from the ZIP-based formats, i.e. the content types of OOXML, or the `pass.json` of the Wallet passes) | Looked into, with `--uncompress`                                               |
| Naming of the mime types | IANA-registered first, never the legacy aliases (i.e. `x-` ones)           | Mixed (IANA-registered, `x-` and legacy ones)                                  |

Mime types told for the same formats, where they differ:

| Format                                    | mime_magic                          | libmagic                        |
| ----------------------------------------- | ----------------------------------- | ------------------------------- |
| WAV                                       | `audio/wav`                         | `audio/x-wav`                   |
| AVI                                       | `video/vnd.avi`                     | `video/x-msvideo`               |
| Matroska                                  | `video/matroska`                    | `video/x-matroska`              |
| ASF (i.e. WMA, WMV)                       | `application/vnd.ms-asf`            | `video/x-ms-asf`                |
| MPEG-4 audio (M4A)                        | `audio/mp4`                         | `audio/x-m4a`                   |
| AAC (ADTS)                                | `audio/aac`                         | `audio/x-hx-aac-adts`           |
| AC-3                                      | `audio/ac3`                         | `audio/vnd.dolby.dd-raw`        |
| E-AC-3                                    | `audio/eac3`                        | `audio/vnd.dolby.dd-raw`        |
| RealAudio                                 | `audio/vnd.rn-realaudio`            | `audio/x-pn-realaudio`          |
| MPEG-4 Visual (elementary stream)         | `video/mp4v-es`                     | `video/mpeg4-generic`           |
| DV                                        | `video/dv`                          | `video/x-dv`                    |
| Flash (SWF)                               | `application/vnd.adobe.flash.movie` | `application/x-shockwave-flash` |
| JPEG 2000 codestream                      | `image/j2c`                         | `image/x-jp2-codestream`        |
| DPX                                       | `image/dpx`                         | `image/x-dpx`                   |
| QOI                                       | `image/qoi`                         | `image/x-qoi`                   |
| ISO 9660 image                            | `application/vnd.efi.iso`           | `application/x-iso9660-image`   |
| XML                                       | `application/xml`                   | `text/xml`                      |
| RSS, Atom, GPX, DASH and other XML-based  | `application/rss+xml` and alike     | `text/xml`                      |
| NEF, ARW and DNG camera raws              | `image/x-nikon-nef` and alike       | `image/tiff`                    |
| RTF                                       | `application/rtf`                   | `text/rtf`                      |
| FDF                                       | `application/fdf`                   | `application/vnd.fdf`           |
| dBase                                     | `application/vnd.dbf`               | `application/x-dbf`             |
| MS Access                                 | `application/vnd.ms-access`         | `application/x-msaccess`        |
| Java class                                | `application/x-java`                | `application/x-java-applet`     |
| Python script                             | `text/x-python`                     | `text/x-script.python`          |
| Tcl script                                | `text/tcl`                          | `text/x-tcl`                    |
| SoundFont                                 | `audio/soundfont`                   | `audio/x-sfbk`                  |
| Windows help (HLP)                        | `application/winhlp`                | `application/x-winhelp`         |
| ZIM                                       | `application/x-openzim`             | `application/x-zim`             |
| USD (ASCII)                               | `model/vnd.usda`                    | `text/plain`                    |

Some formats are described by libmagic without a mime type, and so told as `application/octet-stream` (i.e. EMF, ILBM, AppleDouble, SID, bzip3, CHD, CAF, TTA, WavPack, Squashfs, PAR2, Sun raster and Cineon images, VMDK, VHDX and VDI disk images, Avro, ORC and GGUF files, Lua and Erlang BEAM bytecode), or not recognized at all (i.e. H.264, H.265 and VC-1 elementary streams, TFLite and safetensors models), while `mime_magic` tells all of them.

## Development

Run specs with:

```console
crystal spec
```

And lint the code with (once installed by `shards install`):

```console
./lib/ameba/bin/ameba.cr
```

## Contributing

1. Fork it (<https://github.com/Sija/mime_magic.cr/fork>)
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Commit your changes (`git commit -am 'Add some feature'`)
4. Push to the branch (`git push origin my-new-feature`)
5. Create a new Pull Request

## Contributors

- [Sijawusz Pur Rahnama](https://github.com/Sija) - creator and maintainer
