module MimeMagic
  # Leading chunk IDs of the RIFF formats, the 64-bit variants (`RF64`
  # and `BW64`, used by the long WAV recordings) included.
  private RIFF_IDS = {"RIFF".to_slice, "RF64".to_slice, "BW64".to_slice}

  # Mime types of the RIFF formats (i.e. `RIFF....WEBP`), by the form type
  # following the size of their leading chunk.
  private RIFF_TYPES = {
    "WEBP".to_slice => "image/webp",
    "AVI ".to_slice => "video/vnd.avi",
    "WAVE".to_slice => "audio/wav",
    "RMID".to_slice => "audio/midi",
    # QCELP (i.e. of the older phones' voice recordings)
    "QLCM".to_slice => "audio/qcelp",
    # MPEG videos of the Video CDs
    "CDXA".to_slice => "video/mpeg",
    # Animated cursors of Windows
    "ACON".to_slice => "application/x-navi-animation",
    # Sound banks: SoundFont and Downloadable Sounds (DLS)
    "sfbk".to_slice => "audio/soundfont",
    "DLS ".to_slice => "audio/dls",
  }

  # Mime types of the IFF formats (i.e. `FORM....AIFF`), by the form type
  # following the size of their `FORM` chunk.
  private IFF_TYPES = {
    "AIFF".to_slice => "audio/x-aiff",
    # Compressed AIFF, sharing the mime type
    "AIFC".to_slice => "audio/x-aiff",
    # Interleaved bitmaps of Amiga, and the planar ones of Deluxe Paint
    "ILBM".to_slice => "image/x-ilbm",
    "PBM ".to_slice => "image/x-ilbm",
  }

  # Leading bytes of PNG (and APNG).
  private PNG_MAGIC = Bytes[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

  # Sizes of the BMP info headers (DIB), telling their version: OS/2 1.x
  # (12) and 2.x (16 to 64), Windows 3.x (40), 95/NT4 (108) and 98/2000
  # (124), and Adobe Photoshop ones (52 and 56, with the alpha mask).
  private BMP_INFO_HEADER_SIZES = {12, 16, 24, 40, 48, 52, 56, 64, 108, 124}

  # Leading bytes (EBML header ID) of the Matroska formats (i.e. WebM).
  private EBML_MAGIC = Bytes[0x1A, 0x45, 0xDF, 0xA3]

  # ID of the `DocType` element of the EBML header.
  private EBML_DOC_TYPE_ID = Bytes[0x42, 0x82]

  # Mime types of the Matroska formats, by their EBML `DocType`.
  private MATROSKA_DOC_TYPES = {
    "matroska".to_slice => "video/matroska",
    "webm".to_slice     => "video/webm",
  }

  # Leading bytes of the Ogg pages (`OggS`, followed by the version 0).
  private OGG_MAGIC = "OggS\0".to_slice

  # Mime types of the Ogg formats, by the leading bytes of the
  # identification header of their first stream.
  private OGG_CODECS = {
    # Vorbis, Opus, FLAC and Speex audio
    {"\x01vorbis".to_slice, "audio/ogg"},
    {"OpusHead".to_slice, "audio/ogg"},
    {"\x7FFLAC".to_slice, "audio/ogg"},
    {"Speex   ".to_slice, "audio/ogg"},
    # Theora, Dirac and OGM video, and the Skeleton metadata, leading the
    # streams of the videos
    {"\x80theora".to_slice, "video/ogg"},
    {"BBCD\0".to_slice, "video/ogg"},
    {"\x01video\0\0\0".to_slice, "video/ogg"},
    {"fishead\0".to_slice, "video/ogg"},
  }

  # Leading bytes (the RIFF GUID) of the Sony Wave64 files, followed by the
  # size of the file (8 bytes long) and the WAVE GUID.
  private WAVE64_MAGIC =
    Bytes[0x72, 0x69, 0x66, 0x66, 0x2E, 0x91, 0xCF, 0x11, 0xA5, 0xD6, 0x28, 0xDB, 0x04, 0xC1, 0x00, 0x00]

  # The WAVE GUID of the Sony Wave64 files.
  private WAVE64_FORM =
    Bytes[0x77, 0x61, 0x76, 0x65, 0xF3, 0xAC, 0xD3, 0x11, 0x8C, 0xD1, 0x00, 0xC0, 0x4F, 0x8E, 0xDB, 0x8A]

  # Returns the mime type of the Sony Wave64 audio, told by its RIFF and
  # WAVE GUIDs (with the size of the file in between).
  private def wave64_type(data : Bytes) : String?
    "audio/x-w64" if match?(data, WAVE64_MAGIC) && match?(data, WAVE64_FORM, 24)
  end

  # Returns the mime type of the RIFF and IFF formats, i.e. `RIFF....WEBP`
  # and `FORM....AIFF`, with the size of the leading chunk in between, and of
  # the Erlang BEAM files, being IFF ones led by `FOR1` instead.
  private def chunk_type(data : Bytes) : String?
    return unless (chunk_id = data[0, 4]?) && (form = data[8, 4]?)

    case chunk_id
    when .in?(RIFF_IDS)  then RIFF_TYPES[form]?
    when "FORM".to_slice then IFF_TYPES[form]?
    when "FOR1".to_slice then "application/x-erlang-beam" if form == "BEAM".to_slice
    end
  end

  # Returns the mime type of PNG, or of APNG, when its `acTL` chunk is
  # found before the `IDAT` one, within the *data*.
  #
  # NOTE: Animated PNGs whose `acTL` chunk lies past the *data* (i.e.
  # following some longer chunks) are told as PNG.
  private def png_type(data : Bytes) : String?
    return unless match?(data, PNG_MAGIC)

    offset = PNG_MAGIC.size
    # Each chunk being its length, type, data and CRC (4 bytes long)
    while chunk_size = uint32_be(data, offset)
      break unless chunk_type = data[offset + 4, 4]?
      return "image/apng" if chunk_type == "acTL".to_slice
      break if chunk_type == "IDAT".to_slice
      # Lying past the *data*, its length checked against the bytes left
      break if chunk_size.to_i64 + 12 > data.size - offset

      offset += chunk_size.to_i + 12
    end
    "image/png"
  end

  # Returns the mime type of BMP, told by the size of its info header (at
  # the offset 14), the leading `BM` being too short to tell it alone.
  private def bmp_type(data : Bytes) : String?
    return unless match?(data, "BM".to_slice) && (size = uint32_le(data, 14))

    "image/bmp" if size.in?(BMP_INFO_HEADER_SIZES)
  end

  # The number of the images of the icons (and cursors) at most.
  private MAX_ICON_IMAGES = 256

  # Bits per pixel of the icon images (0 being unspecified).
  private ICON_BIT_DEPTHS = {0_u16, 1_u16, 2_u16, 4_u16, 8_u16, 16_u16, 24_u16, 32_u16}

  # Returns the mime type of ICO and CUR, told by their type (1 and 2), the
  # number of the images (1 to `MAX_ICON_IMAGES`), and their leading
  # directory entry, see `icon_entry?`.
  private def icon_type(data : Bytes) : String?
    return unless match?(data, "\0\0".to_slice) && (type = uint16_le(data, 2)) && type.in?(1, 2)
    return unless (count = uint16_le(data, 4)) && count.in?(1..MAX_ICON_IMAGES)
    return unless icon_entry?(data + 6, count, cursor: type == 2)

    type == 1 ? "image/vnd.microsoft.icon" : "image/x-win-bitmap"
  end

  # Whether the leading *entry* of the icon (or cursor) directory of *count*
  # images is valid, as far as it's found: its reserved byte (0), the color
  # planes (0 or 1) and the bits per pixel of the icons (these being the
  # hotspot of the cursors), and the size and offset of the image (past the
  # directory).
  private def icon_entry?(entry : Bytes, count : UInt16, *, cursor : Bool) : Bool
    return false if entry[3]?.try(&.!= 0)
    unless cursor
      return false if uint16_le(entry, 4).try(&.> 1)
      return false if uint16_le(entry, 6).try { |depth| !depth.in?(ICON_BIT_DEPTHS) }
    end
    return false if uint32_le(entry, 8).try(&.zero?)

    !uint32_le(entry, 12).try(&.< 6 + 16 * count.to_u32)
  end

  # Returns the mime type of the Matroska formats (i.e. WebM), told by the
  # `DocType` of their leading EBML header, or `nil` if it's of another
  # format. Best guessed as Matroska, when cut short before it.
  #
  # NOTE: The audio-only files (i.e. MKA) are told as the video ones, the
  # `DocType` being the same.
  private def matroska_type(data : Bytes) : String?
    return unless match?(data, EBML_MAGIC)
    return "video/matroska" unless doc_type = ebml_doc_type(data)

    MATROSKA_DOC_TYPES[doc_type]?
  end

  # Returns the value of the `DocType` element of the leading EBML header
  # (stripped of the trailing NUL padding), or `nil` if it's cut short
  # before it, or malformed.
  private def ebml_doc_type(data : Bytes) : Bytes?
    offset = EBML_MAGIC.size
    header_size, length = ebml_vint(data, offset) || return
    offset += length
    header_end = header_size < data.size - offset ? offset + header_size.to_i : data.size

    while offset < header_end
      # IDs keep their length marker, hence are compared as they are
      _, id_length = ebml_vint(data, offset) || return
      id = data[offset, id_length]
      offset += id_length
      size, length = ebml_vint(data, offset) || return
      offset += length
      return if size > data.size - offset

      if id == EBML_DOC_TYPE_ID
        doc_type = data[offset, size.to_i]
        return doc_type[0, (doc_type.rindex { |byte| byte != 0 } || -1) + 1]
      end
      offset += size.to_i
    end
  end

  # Returns the value of the EBML variable-size integer at the *offset* of
  # the *data*, along with its length (told by the leading zero bits of its
  # first byte), or `nil` if it's cut short or malformed.
  private def ebml_vint(data : Bytes, offset : Int32) : {UInt64, Int32}?
    return unless (first = data[offset]?) && first != 0
    length = first.leading_zeros_count.to_i + 1
    return unless bytes = data[offset, length]?

    value = (first & (0xFF_u8 >> length)).to_u64
    bytes[1..].each do |byte|
      value = (value << 8) | byte
    end
    {value, length}
  end

  # Returns the mime type of the Ogg formats, told by the identification
  # header of their first stream, which follows the 27 bytes long page
  # header and its segment table (of as many bytes as told by the last
  # byte of the header). Told as the generic Ogg, when it's of another
  # codec, or cut short before it.
  private def ogg_type(data : Bytes) : String?
    return unless match?(data, OGG_MAGIC)

    if segments = data[26]?
      offset = 27 + segments
      OGG_CODECS.each do |(codec, type)|
        return type if match?(data, codec, offset)
      end
    end
    "application/ogg"
  end
end
