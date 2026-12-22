module MimeMagic
  # Types of the leading box of the ISO base media formats, carrying their
  # brands: `ftyp` of the files and `styp` of the (i.e. DASH) segments.
  private FTYP_BOX_TYPES = {"ftyp".to_slice, "styp".to_slice}

  # Mime types of the ISO base media formats (i.e. `....ftypisom`), by the
  # major brand of their leading `ftyp` box. Other brands are left untold,
  # rather than mistaken for these.
  private FTYP_BRANDS = {
    # HEIF images (and their sequences), HEVC-coded ones being HEIC
    "heic".to_slice => "image/heic",
    "heim".to_slice => "image/heic",
    "heis".to_slice => "image/heic",
    "heix".to_slice => "image/heic",
    "hevc".to_slice => "image/heic-sequence",
    "hevm".to_slice => "image/heic-sequence",
    "hevs".to_slice => "image/heic-sequence",
    "hevx".to_slice => "image/heic-sequence",
    "mif1".to_slice => "image/heif",
    "miaf".to_slice => "image/heif",
    "msf1".to_slice => "image/heif-sequence",
    # HEIF images (and their sequences), AVC-coded ones
    "avci".to_slice => "image/avci",
    "avcs".to_slice => "image/avcs",
    # AVIF images and sequences alike, sharing a single mime type
    "avif".to_slice => "image/avif",
    "avis".to_slice => "image/avif",
    # 3GPP, including its extended, general, progressive download and
    # streaming server profiles, and 3GPP2
    "3gp1".to_slice => "video/3gpp",
    "3gp2".to_slice => "video/3gpp",
    "3gp3".to_slice => "video/3gpp",
    "3gp4".to_slice => "video/3gpp",
    "3gp5".to_slice => "video/3gpp",
    "3gp6".to_slice => "video/3gpp",
    "3gp7".to_slice => "video/3gpp",
    "3ge6".to_slice => "video/3gpp",
    "3ge7".to_slice => "video/3gpp",
    "3gg6".to_slice => "video/3gpp",
    "3gr6".to_slice => "video/3gpp",
    "3gs6".to_slice => "video/3gpp",
    "3gs7".to_slice => "video/3gpp",
    "3g24".to_slice => "video/3gpp2",
    "3g25".to_slice => "video/3gpp2",
    "3g26".to_slice => "video/3gpp2",
    "3g2a".to_slice => "video/3gpp2",
    "3g2b".to_slice => "video/3gpp2",
    "3g2c".to_slice => "video/3gpp2",
    "KDDI".to_slice => "video/3gpp2",
    # MPEG-4 audio (i.e. iTunes, Adobe Flash and Nero AAC)
    "M4A ".to_slice => "audio/mp4",
    "M4B ".to_slice => "audio/mp4",
    "M4P ".to_slice => "audio/mp4",
    # ...padded with NUL by some of the writers
    "M4A\0".to_slice => "audio/mp4",
    "M4B\0".to_slice => "audio/mp4",
    "M4P\0".to_slice => "audio/mp4",
    "F4A ".to_slice  => "audio/mp4",
    "F4B ".to_slice  => "audio/mp4",
    "NDAS".to_slice  => "audio/mp4",
    # Audible audiobooks
    "aax ".to_slice => "audio/vnd.audible.aax",
    "aaxc".to_slice => "audio/vnd.audible.aaxc",
    # MPEG-4 videos
    "M4V ".to_slice  => "video/mp4",
    "M4V\0".to_slice => "video/mp4",
    "M4VH".to_slice  => "video/mp4",
    "M4VP".to_slice  => "video/mp4",
    "F4V ".to_slice  => "video/mp4",
    # As written by FFmpeg
    "f4v ".to_slice => "video/mp4",
    "F4P ".to_slice => "video/mp4",
    "avc1".to_slice => "video/mp4",
    "dash".to_slice => "video/mp4",
    "iso2".to_slice => "video/mp4",
    "iso3".to_slice => "video/mp4",
    "iso4".to_slice => "video/mp4",
    "iso5".to_slice => "video/mp4",
    "iso6".to_slice => "video/mp4",
    "iso7".to_slice => "video/mp4",
    "iso8".to_slice => "video/mp4",
    "iso9".to_slice => "video/mp4",
    "isom".to_slice => "video/mp4",
    "mp41".to_slice => "video/mp4",
    "mp42".to_slice => "video/mp4",
    "mp4v".to_slice => "video/mp4",
    "mp71".to_slice => "video/mp4",
    "mmp4".to_slice => "video/mp4",
    # DASH media segments (in their leading `styp` box)
    "msdh".to_slice => "video/mp4",
    "msix".to_slice => "video/mp4",
    # Smooth Streaming (fragmented MPEG-4) videos
    "isml".to_slice => "video/mp4",
    "piff".to_slice => "video/mp4",
    # Nero Digital videos
    "NDSC".to_slice => "video/mp4",
    "NDSH".to_slice => "video/mp4",
    "NDSM".to_slice => "video/mp4",
    "NDSP".to_slice => "video/mp4",
    "NDSS".to_slice => "video/mp4",
    "NDXC".to_slice => "video/mp4",
    "NDXH".to_slice => "video/mp4",
    "NDXM".to_slice => "video/mp4",
    "NDXP".to_slice => "video/mp4",
    "NDXS".to_slice => "video/mp4",
    # Sony XAVC S (and older Sony) videos, being MPEG-4 ones
    "MSNV".to_slice => "video/mp4",
    "XAVC".to_slice => "video/mp4",
    # Canon PowerShot videos, being MPEG-4 ones
    "caqv".to_slice => "video/mp4",
    # QuickTime, as well as the Sony one
    "qt  ".to_slice => "video/quicktime",
    "mqt ".to_slice => "video/quicktime",
    # DVB file format
    "dby1".to_slice => "video/vnd.dvb.file",
    "dsms".to_slice => "video/vnd.dvb.file",
    "dts1".to_slice => "video/vnd.dvb.file",
    "dts2".to_slice => "video/vnd.dvb.file",
    "dts3".to_slice => "video/vnd.dvb.file",
    "dxo ".to_slice => "video/vnd.dvb.file",
    "dmb1".to_slice => "video/vnd.dvb.file",
    "dmpf".to_slice => "video/vnd.dvb.file",
    "drc1".to_slice => "video/vnd.dvb.file",
    "dv1a".to_slice => "video/vnd.dvb.file",
    "dv1b".to_slice => "video/vnd.dvb.file",
    "dv2a".to_slice => "video/vnd.dvb.file",
    "dv2b".to_slice => "video/vnd.dvb.file",
    "dv3a".to_slice => "video/vnd.dvb.file",
    "dv3b".to_slice => "video/vnd.dvb.file",
    "dvr1".to_slice => "video/vnd.dvb.file",
    "dvt1".to_slice => "video/vnd.dvb.file",
    # Canon CR3 raw images (shared by the CRM raw videos, which can't be
    # told apart by the leading bytes, hence are told as such)
    "crx ".to_slice => "image/x-canon-cr3",
  }

  # Generic brands of the HEIF images (and their sequences), refined by the
  # compatible brands following them (i.e. `mif1` along with `avif`).
  private HEIF_GENERIC_BRANDS = {"mif1".to_slice, "miaf".to_slice, "msf1".to_slice}

  # Mime types of the more specific formats, told by the compatible brands
  # of the generic HEIF ones.
  private HEIF_SPECIFIC_TYPES = {"image/avif", "image/heic", "image/heic-sequence", "image/avci"}

  # Types of the (full) boxes leading the fragmented MPEG-4 media segments
  # (i.e. of DASH, HLS or CMAF) lacking the `styp` box, ahead of the movie
  # fragment: the segment index, event message and producer reference time.
  private MP4_SEGMENT_FULL_BOXES = {"sidx".to_slice, "emsg".to_slice, "prft".to_slice}

  # Types of the boxes following the `MP4_SEGMENT_FULL_BOXES` within the
  # fragmented MPEG-4 media segments.
  private MP4_SEGMENT_BOXES = {
    "sidx".to_slice, "ssix".to_slice, "emsg".to_slice, "prft".to_slice,
    "moof".to_slice, "free".to_slice,
  }

  # Types of the leading atoms of the legacy QuickTime videos (i.e. of the
  # older cameras), lacking the `ftyp` box.
  private QUICKTIME_ATOMS = {
    "moov".to_slice, "mdat".to_slice, "wide".to_slice,
    "free".to_slice, "skip".to_slice, "pnot".to_slice,
  }

  # Variants of the signature box type of the JPEG 2000 family files
  # (the latter being of its early drafts).
  private JPEG2000_SIGNATURES = {"jP  ".to_slice, "jP2 ".to_slice}

  # Mime types of the JPEG 2000 family formats, by the brand of their
  # `ftyp` box, following the signature box.
  private JPEG2000_BRANDS = {
    "jp2 ".to_slice => "image/jp2",
    "jpx ".to_slice => "image/jpx",
    "jpm ".to_slice => "image/jpm",
    "mjp2".to_slice => "video/mj2",
    "mj2s".to_slice => "video/mj2",
  }

  # Returns the mime type of the ISO base media formats (i.e. `....ftypisom`,
  # the size of the leading box coming first, its first byte being 0, the box
  # being short), told by the major brand of their leading `ftyp` (or `styp`)
  # box, or by its compatible brands, when it's generic (i.e. `mif1`, refined
  # by `avif`) or unknown (i.e. of a vendor, compatible with `isom`). Returns
  # `UntoldType` if it's of other brands altogether, its size (i.e.
  # `\0\0\0\x01` for the 64-bit one) matching the start codes of the
  # elementary streams otherwise.
  private def iso_bmff_type(data : Bytes) : (String | UntoldType)?
    return unless data[0]? == 0 && data[4, 4]?.in?(FTYP_BOX_TYPES)

    # Of the size 1, its (64-bit) size follows, the brand following it
    header_size = uint32_be(data, 0) == 1 ? 16 : 8
    return UntoldType.new unless brand = data[header_size, 4]?

    major_type = FTYP_BRANDS[brand]?
    if major_type.nil? || brand.in?(HEIF_GENERIC_BRANDS)
      if type = compatible_brand_type(data, header_size, &.in?(HEIF_SPECIFIC_TYPES))
        return type
      end
    end

    major_type ||
      compatible_brand_type(data, header_size) { true } ||
      UntoldType.new
  end

  # Returns the mime type of the first of the (known) compatible brands of
  # the leading `ftyp` box (following its header of the given size, the
  # major brand and the minor version) accepted by the given block, if any.
  private def compatible_brand_type(data : Bytes, header_size : Int32, & : String -> Bool) : String?
    return unless box_size = uint32_be(data, header_size == 16 ? 12 : 0)
    # The high half of the 64-bit size being set, the box lies past the *data*
    box_size = UInt32::MAX if header_size == 16 && uint32_be(data, 8) != 0
    limit = box_size < data.size ? box_size.to_i : data.size

    (header_size + 8).step(to: limit - 4, by: 4) do |offset|
      if (type = FTYP_BRANDS[data[offset, 4]]?) && yield type
        return type
      end
    end
  end

  # Returns the mime type of the fragmented MPEG-4 media segments lacking the
  # `styp` box (i.e. of DASH, HLS or CMAF), led by the movie fragment (`moof`),
  # its first box being the movie fragment header (`mfhd`, 16 bytes long, of
  # the version 0), or by one of the `MP4_SEGMENT_FULL_BOXES` (of the version
  # 0 or 1), followed by another box of the segment. When the latter lies past
  # the *data*, the size of the leading box is expected to fit in 3 bytes,
  # unlike the one of the text (i.e. `abcdsidx`), being short.
  private def mp4_segment_type(data : Bytes) : String?
    "video/mp4" if mp4_segment?(data)
  end

  # Whether the *data* is of the fragmented MPEG-4 media segments, see
  # `mp4_segment_type`.
  private def mp4_segment?(data : Bytes) : Bool
    return false unless (size = uint32_be(data, 0)) && (type = data[4, 4]?)

    if type == "moof".to_slice
      return uint32_be(data, 8) == 16 && match?(data, "mfhd".to_slice, 12) && data[16]? == 0
    end
    unless type.in?(MP4_SEGMENT_FULL_BOXES) && size >= 12 && data[8]?.in?(0, 1)
      return false
    end

    if size <= data.size - 8
      data[size.to_i + 4, 4]?.in?(MP4_SEGMENT_BOXES)
    else
      data[0] == 0
    end
  end

  # Returns the mime type of the legacy QuickTime videos, starting with one
  # of the `QUICKTIME_ATOMS`, rather than with the `ftyp` box. The size of
  # the atom coming first, its bytes aren't all characters of the text (i.e.
  # the names of the tar archive members, or the C code calling `free`), and
  # the `wide` atom is 8 bytes long.
  private def quicktime_type(data : Bytes) : String?
    "video/quicktime" if quicktime?(data)
  end

  # Whether the *data* is of the legacy QuickTime videos, see `quicktime_type`.
  private def quicktime?(data : Bytes) : Bool
    return false unless (atom = data[4, 4]?) && atom.in?(QUICKTIME_ATOMS)
    return uint32_be(data, 0) == 8 if atom == "wide".to_slice

    # Its size not being 4 characters of the text (i.e. `\t}\n\t`, of the
    # C code calling `free`)
    !data[0, 4].all? do |byte|
      byte.in?(0x20..0x7E) || byte.unsafe_chr.ascii_whitespace?
    end
  end

  # Returns the mime type of the JPEG 2000 family formats (i.e. JPX or
  # Motion JPEG 2000), told by the brand of the `ftyp` box following their
  # signature box. Best guessed as JP2 (the baseline format) when cut short
  # before it, or of another brand.
  private def jpeg2000_type(data : Bytes) : String?
    return unless match?(data, "\0\0\0\x0C".to_slice) && data[4, 4]?.in?(JPEG2000_SIGNATURES)
    return unless match?(data, "\r\n\x87\n".to_slice, 8)

    if match?(data, "ftyp".to_slice, 16) && (brand = data[20, 4]?)
      type = JPEG2000_BRANDS[brand]?
    end
    type || "image/jp2"
  end
end
