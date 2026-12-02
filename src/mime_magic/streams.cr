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

      # Followed by the adaptation field control (of the 4th byte) not being
      # the reserved one (`0b00`), if found
      synced = (0...Math.min(packets, 5)).all? do |index|
        start = offset + index * packet_size
        data[start] == 0x47 && data[start + 3]?.try(&.& 0x30) != 0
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

  # Second bytes of the MPEG-1/2 Layer I (MP1) frame headers, following the
  # sync (`0xFF`), but for the MPEG-1 ones with the CRC (`0xFE`), being the
  # byte order mark of UTF-16.
  private MPEG_LAYER1_FRAME_HEADERS = Bytes[0xFF, 0xF7, 0xF6]

  # Bitrates (in kbps) of MPEG-2 Layer I, by their index in the frame header
  # (the MPEG-1 ones being the multiples of 32).
  private MPEG2_LAYER1_BITRATES = {0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256}

  # Second bytes of the ADTS frame headers of AAC, following the sync (`0xFF`):
  # MPEG-4 and MPEG-2 alike, with and without the CRC.
  private ADTS_FRAME_HEADERS = Bytes[0xF1, 0xF0, 0xF9, 0xF8]

  # Bitrates (in kbps) of MPEG-1 Layer II and Layer III, and of MPEG-2 and
  # MPEG-2.5 (both layers alike), by their index in the frame header.
  private MPEG1_LAYER2_BITRATES = {0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384}
  private MPEG1_LAYER3_BITRATES = {0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320}
  private MPEG2_BITRATES        = {0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160}

  # Sampling rates (in Hz) of MPEG-1, MPEG-2 and MPEG-2.5, by their index in
  # the frame header.
  private MPEG1_SAMPLING_RATES  = {44100, 48000, 32000}
  private MPEG2_SAMPLING_RATES  = {22050, 24000, 16000}
  private MPEG25_SAMPLING_RATES = {11025, 12000, 8000}

  # Returns the mime type of MP3 (as well as MP2 and MP1), and AAC (in the ADTS stream), told
  # by the frame sync, and their frame header (see `mpeg_audio_frame?`,
  # `mpeg_layer1_frame?` and
  # `adts_frame?`), the ID3v2 tagged ones being told by `id3_type`.
  private def mpeg_audio_type(data : Bytes) : String?
    return unless data[0]? == 0xFF && (header = data[1]?)

    if header.in?(MPEG_LAYER1_FRAME_HEADERS)
      "audio/mpeg" if mpeg_layer1_frame?(data, header)
    elsif header.in?(MPEG_AUDIO_FRAME_HEADERS)
      "audio/mpeg" if mpeg_audio_frame?(data, header)
    elsif header.in?(ADTS_FRAME_HEADERS)
      "audio/aac" if adts_frame?(data)
    end
  end

  # Whether the MPEG audio frame leading the *data* (following the sync and
  # the given *header* byte) is valid, as far as it's found: its bitrate (not
  # the invalid one, `0xF`, nor the free format, `0`, being all but unused,
  # the size of its frames not being told) and sampling rate (not the
  # reserved one), and the frame following it (of the same version and
  # layer), at the offset told by them.
  private def mpeg_audio_frame?(data : Bytes, header : UInt8) : Bool
    return true unless byte = data[2]?
    return false if (byte >> 4).in?(0x0, 0xF) || (byte >> 2) & 0x03 == 0x03
    return true unless following = data[mpeg_audio_frame_size(header, byte), 2]?

    following[0] == 0xFF && following[1] | 0x01 == header | 0x01
  end

  # Whether the MPEG audio Layer I frame leading the *data* is valid, see
  # `mpeg_audio_frame?`. The 2 frames following it (of the same bitrate and
  # sampling rate, but for the padding) need to be found, as its header alone
  # is common in the binary data.
  private def mpeg_layer1_frame?(data : Bytes, header : UInt8) : Bool
    offset = 0
    2.times do
      return false unless byte = data[offset + 2]?
      return false unless size = mpeg_layer1_frame_size(header, byte)

      offset += size
      return false unless following = data[offset, 3]?
      return false unless following[0] == 0xFF && following[1] == header && following[2] & 0xFC == byte & 0xFC
    end
    true
  end

  # Returns the size of the MPEG audio Layer I frame of the given *header*
  # bytes, see `mpeg_audio_frame_size`, or `nil` if its bitrate or sampling
  # rate is invalid.
  private def mpeg_layer1_frame_size(header : UInt8, byte : UInt8) : Int32?
    index, rate = byte >> 4, (byte >> 2) & 0x03
    return if index.in?(0x0, 0xF) || rate == 0x03

    mpeg1 = header == 0xFF
    bitrate = mpeg1 ? index.to_i * 32 : MPEG2_LAYER1_BITRATES[index]
    sampling_rate = (mpeg1 ? MPEG1_SAMPLING_RATES : MPEG2_SAMPLING_RATES)[rate]
    # Of 384 samples, in the slots of 4 bytes
    (12_000 * bitrate // sampling_rate + ((byte >> 1) & 0x01)) * 4
  end

  # Returns the size of the MPEG audio frame of the given *header* bytes (the
  # one following the sync, and the one following it), of a known bitrate.
  private def mpeg_audio_frame_size(header : UInt8, byte : UInt8) : Int32
    version = (header >> 3) & 0x03
    layer3 = (header >> 1) & 0x03 == 0x01
    bitrates, rates =
      case version
      when 0x03 then {layer3 ? MPEG1_LAYER3_BITRATES : MPEG1_LAYER2_BITRATES, MPEG1_SAMPLING_RATES}
      when 0x02 then {MPEG2_BITRATES, MPEG2_SAMPLING_RATES}
      else           {MPEG2_BITRATES, MPEG25_SAMPLING_RATES}
      end
    bitrate = bitrates[byte >> 4]
    # Of 1152 samples, but for the MPEG-2 (and 2.5) Layer III ones, of 576
    factor = version != 0x03 && layer3 ? 72_000 : 144_000
    factor * bitrate // rates[(byte >> 2) & 0x03] + ((byte >> 1) & 0x01)
  end

  # Whether the ADTS frame leading the *data* is valid, as far as it's found:
  # its sampling rate (up to 7350 Hz, `0xC`), its size (including the header,
  # 7 bytes long at least, and up to 768 bytes per channel and raw data block,
  # see `max_adts_frame_size`), and the frame following it, at the offset
  # told by its size.
  private def adts_frame?(data : Bytes) : Bool
    return true unless byte = data[2]?
    return false if (byte >> 2) & 0x0F > 0x0C
    return true unless size_bytes = data[3, 4]?

    size = ((size_bytes[0] & 0x03).to_i << 11) | (size_bytes[1].to_i << 3) | (size_bytes[2] >> 5)
    return false unless size.in?(7..max_adts_frame_size(byte, size_bytes[0], size_bytes[3]))
    return true unless following = data[size, 2]?

    following[0] == 0xFF && following[1] & 0xF6 == 0xF0
  end

  # Returns the size of the ADTS frame at most, told by its channel
  # configuration (the 3 bits spanning the given 3rd and 4th bytes of its
  # header, 0 being told in the stream, hence taken as 8 channels, as of
  # the 7th one) and the number of the raw data blocks (the 7th byte): up to
  # 768 bytes (6144 bits) per channel and block, along with the header (and
  # its CRC).
  private def max_adts_frame_size(third : UInt8, fourth : UInt8, seventh : UInt8) : Int32
    channels = ((third & 0x01).to_i << 2) | (fourth >> 6)
    channels = 8 if channels.in?(0, 7)
    9 + 768 * channels * ((seventh & 0x03) + 1)
  end
end
