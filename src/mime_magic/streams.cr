module MimeMagic
  # Size of the MPEG transport stream packets, and of the ones prefixed by
  # the 4 bytes long timestamp (i.e. of the AVCHD camcorders, M2TS / MTS).
  private MPEG_TS_PACKET_SIZES = {188, 192}

  # Returns the mime type of AC-3 and E-AC-3 (`\x0B\x77...`), sharing the
  # sync word, told apart by the `bsid` (the upper 5 bits of the 6th byte):
  # up to 10 for AC-3, 11 to 16 for E-AC-3, anything else being invalid.
  # Told as AC-3, the far more common one, when cut short before it.
  private def ac3_type(data : Bytes) : String?
    return unless match?(data, "\x0B\x77".to_slice)
    return "audio/ac3" unless byte = data[5]?

    case byte >> 3
    when ..10   then "audio/ac3"
    when 11..16 then "audio/eac3"
    end
  end

  # Profiles of H.264 (`profile_idc`), from Baseline (66) to the Multiview
  # and the scalable ones.
  private H264_PROFILES = Bytes[66, 77, 88, 100, 110, 122, 244, 44, 83, 86, 118, 128, 134, 135, 138, 139, 144]

  # Returns the mime type of the H.264 and H.265 (HEVC) elementary streams
  # in the Annex B byte stream format (i.e. of the dashcams and drones),
  # told by the leading NAL unit following the start code, being either
  # a parameter set (SPS for H.264, VPS for H.265) or an access unit
  # delimiter.
  private def annex_b_type(data : Bytes) : String?
    offset =
      case
      when match?(data, "\0\0\0\x01".to_slice) then 4
      when match?(data, "\0\0\x01".to_slice)   then 3
      else
        return
      end
    return unless header = data[offset]?
    # The forbidden zero bit set, being of another format (i.e. MPEG)
    return if header.bit(7) == 1

    # Followed by the layer ID (0) and temporal ID (+ 1) for H.265
    if data[offset + 1]? == 0x01 && ((header >> 1) & 0x3F).in?(32, 35)
      return "video/h265"
    end
    case header & 0x1F
    when 7
      # The sequence parameter set, followed by its profile
      "video/h264" if data[offset + 1]?.try(&.in?(H264_PROFILES)) != false
    when 9
      # The access unit delimiter, followed by the picture type (3 bits) and
      # the stop bit
      "video/h264" if data[offset + 1]?.try { |byte| byte & 0x1F == 0x10 } != false
    end
  end

  # Returns the mime type of the MPEG transport streams (i.e. of the AVCHD
  # camcorders), told by the sync byte (`0x47`) leading each of their first
  # 3 packets (or more, up to 5, within the *data*), following the
  # timestamp of the 192 bytes long ones.
  private def mpeg_ts_type(data : Bytes) : String?
    MPEG_TS_PACKET_SIZES.find_value do |packet_size|
      offset = packet_size - 188
      packets = (data.size - offset + packet_size - 1) // packet_size
      next if packets < 3

      synced = (0...Math.min(packets, 5)).all? do |index|
        data[offset + index * packet_size] == 0x47
      end
      "video/mp2t" if synced
    end
  end

  # Returns the mime type of the audio led by the ID3v2 tag, validated by
  # its version (2.2 to 2.4), revision (0), flags (only the upper 4 bits
  # being defined) and the syncsafe size (each byte lacking the highest
  # bit): FLAC or AAC (ADTS), when found following the tag, MP3 otherwise,
  # being by far the most common (i.e. when the tag, with the cover art,
  # lies past the *data*).
  private def id3_type(data : Bytes) : String?
    return unless match?(data, "ID3".to_slice) && (header = data[0, 10]?)
    return unless header[3].in?(2..4) && header[4] == 0
    return unless header[5] & 0x0F == 0
    return unless header[6, 4].all? { |byte| byte < 0x80 }

    size = header[6, 4].reduce(0) { |sum, byte| (sum << 7) | byte }
    # Followed by the footer (10 bytes long), when so flagged
    offset = 10 + size + (header[5].bit(4) == 1 ? 10 : 0)

    return "audio/flac" if match?(data, "fLaC".to_slice, offset)
    return "audio/aac" if data[offset]? == 0xFF && data[offset + 1]?.try(&.in?(0xF0, 0xF1, 0xF8, 0xF9))

    "audio/mpeg"
  end

  # Second bytes of the MPEG audio frame headers, following the sync (`0xFF`):
  # MPEG-1/2 Layer III (MP3) and Layer II (MP2), and MPEG-2.5 Layer III, with
  # and without the CRC.
  private MPEG_AUDIO_FRAME_HEADERS = Bytes[0xFB, 0xFA, 0xF3, 0xF2, 0xFD, 0xFC, 0xF5, 0xF4, 0xE3, 0xE2]

  # Second bytes of the ADTS frame headers of AAC, following the sync (`0xFF`):
  # MPEG-4 and MPEG-2 alike, with and without the CRC.
  private ADTS_FRAME_HEADERS = Bytes[0xF1, 0xF0, 0xF9, 0xF8]

  # Returns the mime type of MP3 (and MP2), and AAC (in the ADTS stream), told
  # by the frame sync, and their frame header: the bitrate (not the invalid
  # one, `0xF`) and the sampling rate (not the reserved one) of MP3, and the
  # sampling rate (up to 7350 Hz, `0xC`) of AAC (the ID3v2 tagged ones being
  # told by `id3_type`).
  private def mpeg_audio_type(data : Bytes) : String?
    return unless data[0]? == 0xFF && (header = data[1]?)

    byte = data[2]?
    if header.in?(MPEG_AUDIO_FRAME_HEADERS)
      "audio/mpeg" if byte.nil? || (byte >> 4 != 0xF && (byte >> 2) & 0x03 != 0x03)
    elsif header.in?(ADTS_FRAME_HEADERS)
      "audio/aac" if byte.nil? || (byte >> 2) & 0x0F <= 0x0C
    end
  end
end
