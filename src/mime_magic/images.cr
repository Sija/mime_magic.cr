module MimeMagic
  # Versions of the PCX images (0 and 2 to 5, the 1st one being unused).
  private PCX_VERSIONS = {0, 2, 3, 4, 5}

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
  # (1, 2, 4 or 8), the bounds of the image (the far ones not being both 0),
  # and the color planes (1 to 4) and the bytes per line (even, and not 0),
  # if found within the *data*, rather than the reserved byte, not zeroed by
  # all of the writers.
  private def pcx_type(data : Bytes) : String?
    return unless (header = data[0, 12]?) && header[0] == 0x0A
    return unless header[1].in?(PCX_VERSIONS) && header[2].in?(0, 1) && header[3].in?(1, 2, 4, 8)
    return unless uint32_be(header, 8) != 0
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

  # Returns the mime type of JPEG, and JPEG-LS, by its start of frame marker
  # (SOF55), told by the start of image marker followed by another marker
  # (`0xC0` to `0xFF`, the latter being of the fill bytes preceding one).
  private def jpeg_type(data : Bytes) : String?
    return unless match?(data, "\xFF\xD8\xFF".to_slice)

    case data[3]?
    when 0xF7            then "image/jls"
    when nil, 0xC0..0xFF then "image/jpeg"
    end
  end
end
