module MimeMagic
  # Versions of the PCX images (0 and 2 to 5, the 1st one being unused).
  private PCX_VERSIONS = {0, 2, 3, 4, 5}

  # Makers of the cameras writing the TIFF-based raw images, and their mime
  # types, see `raw_tiff_type`.
  private RAW_TIFF_MAKERS = {
    {"NIKON".to_slice, "image/x-nikon-nef"},
    {"SONY".to_slice, "image/x-sony-arw"},
  }

  # Returns the mime type of the TIFF-based camera raws, told by the tags of
  # their first directory: `DNGVersion` of DNG, and the maker (`Make`) of NEF
  # and ARW, the image it describes being the thumbnail (per `NewSubfileType`),
  # unlike the one of the TIFF images exported from them. The directory needs
  # to lie within the *data* as a whole to tell the latter, as DNG (converted
  # from them) has these tags too. Told as TIFF otherwise.
  private def raw_tiff_type(data : Bytes) : String?
    case data[0, 4]?
    when "II*\0".to_slice then raw_tiff_type(data, IO::ByteFormat::LittleEndian)
    when "MM\0*".to_slice then raw_tiff_type(data, IO::ByteFormat::BigEndian)
    end
  end

  # :ditto:
  private def raw_tiff_type(data : Bytes, format) : String?
    return unless (bytes = data[4, 4]?) && (offset = format.decode(UInt32, bytes)) <= data.size - 2

    offset = offset.to_i
    thumbnail = false
    maker = nil

    format.decode(UInt16, data[offset, 2]).times do |index|
      # Each being the tag, the type, the number of the values, and the value
      # (or its offset)
      return unless entry = data[offset + 2 + index.to_i * 12, 12]?

      case format.decode(UInt16, entry)
      when   254 then thumbnail = format.decode(UInt32, entry + 8).bit(0) == 1
      when   271 then maker = format.decode(UInt32, entry + 8)
      when 50706 then return "image/x-adobe-dng"
      end
    end
    return unless thumbnail && maker && maker < data.size

    RAW_TIFF_MAKERS.find_value do |(name, type)|
      type if match?(data, name, maker.to_i)
    end
  end

  # Returns the mime type of FLIF, told by its magic number, followed by the
  # format (the interlacing and animation, along with the number of the
  # channels) and the bytes per channel (`0` to `2`), unlike the text.
  private def flif_type(data : Bytes) : String?
    return unless match?(data, "FLIF".to_slice) && (format = data[4]?)

    "image/flif" if (format >> 4).in?(3..6) && (format & 0x0F).in?(1, 3, 4) && data[5]?.try(&.in?('0'.ord..'2'.ord))
  end

  # Returns the mime type of farbfeld, told by its magic number, followed by
  # the width and the height (4 bytes each, below 2^24, that is led by 0),
  # unlike the text.
  private def farbfeld_type(data : Bytes) : String?
    return unless match?(data, "farbfeld".to_slice)
    return unless (width = uint32_be(data, 8)) && (height = uint32_be(data, 12))

    "image/x-farbfeld" if width.in?(1..0xFFFFFF) && height.in?(1..0xFFFFFF)
  end

  # Returns the mime type of the SGI images, told by their magic number
  # (`0x01DA`), storage (0 for verbatim, 1 for RLE), the bytes per channel
  # (1 or 2), the number of the dimensions (1 to 3), and the size of the
  # image (its width and height not being both 0).
  private def sgi_type(data : Bytes) : String?
    return unless uint16_be(data, 0) == 0x01DA && data[2]?.in?(0, 1) && data[3]?.in?(1, 2)
    return unless (dimensions = uint16_be(data, 4)) && dimensions.in?(1..3)

    "image/x-sgi" if (size = uint32_be(data, 6)) && size != 0
  end

  # Returns the mime type of the X Window System dumps (XWD), told by their
  # version (7), the size of their header (at least 100 bytes), the format
  # of the pixmap (0 to 2) and its depth (1 to 32 bits).
  private def xwd_type(data : Bytes) : String?
    return unless uint32_be(data, 4) == 7 && (header_size = uint32_be(data, 0)) && header_size >= 100
    return unless (format = uint32_be(data, 8)) && format <= 2
    return unless (depth = uint32_be(data, 12)) && depth.in?(1..32)

    "image/x-xwindowdump"
  end

  # Returns the mime type of the PCX images, told by their magic number
  # (`0x0A`), version, encoding (0 for none, 1 for RLE), the bits per pixel
  # (1, 2, 4 or 8), the bounds of the image (inclusive, the far ones not
  # preceding the near ones), and the color planes (1 to 4) and the bytes
  # per line (even, and not 0), if found within the *data*, rather than the
  # reserved byte, not zeroed by all of the writers.
  private def pcx_type(data : Bytes) : String?
    return unless (header = data[0, 12]?) && header[0] == 0x0A
    return unless header[1].in?(PCX_VERSIONS) && header[2].in?(0, 1) && header[3].in?(1, 2, 4, 8)
    return unless pcx_bounds?(header)
    return if data[65]?.try { |planes| !planes.in?(1..4) }
    return if uint16_le(data, 66).try { |bytes| bytes.zero? || bytes.odd? }

    "image/vnd.zbrush.pcx"
  end

  # Returns the mime type of the GIMP brushes (of the versions 2 and 3) and
  # patterns (of the version 1), told by their magic number at the offset 20,
  # following the size of the header and the version (both big-endian).
  private def gimp_type(data : Bytes) : String?
    return unless version = uint32_be(data, 4)
    return "image/x-gimp-gbr" if version.in?(2, 3) && match?(data, "GIMP".to_slice, 20)

    "image/x-gimp-pat" if version == 1 && match?(data, "GPAT".to_slice, 20)
  end

  # The number of the leading segments `jpeg_type` walks through, at most.
  private MAX_JPEG_LEADING_SEGMENTS = 16

  # Returns the mime type of JPEG, and JPEG-LS, told by the start of image
  # marker followed by another marker (`0xC0` to `0xFE`, following the fill
  # bytes, `0xFF`, if any): the start of frame one of JPEG-LS (SOF55),
  # following the application (i.e. SPIFF) and comment segments, if any,
  # found within the *data*.
  private def jpeg_type(data : Bytes) : String?
    return unless match?(data, "\xFF\xD8\xFF".to_slice)

    offset = 2
    MAX_JPEG_LEADING_SEGMENTS.times do |index|
      # Skipping the fill bytes preceding the marker
      while data[offset + 1]? == 0xFF
        offset += 1
      end
      break unless marker = data[offset + 1]?
      return if index.zero? && marker < 0xC0
      return "image/jls" if marker == 0xF7
      break unless marker.in?(0xE0..0xEF) || marker == 0xFE
      break unless length = uint16_be(data, offset + 2)

      offset += 2 + length
      break unless data[offset]? == 0xFF
    end
    "image/jpeg"
  end

  # Whether the bounds of the PCX image (inclusive, little-endian) are valid,
  # the far ones (`Xmax` and `Ymax`) not preceding the near ones.
  private def pcx_bounds?(header : Bytes) : Bool
    return false unless (x_min = uint16_le(header, 4)) && (y_min = uint16_le(header, 6))
    return false unless (x_max = uint16_le(header, 8)) && (y_max = uint16_le(header, 10))

    x_max >= x_min && y_max >= y_min
  end
end
