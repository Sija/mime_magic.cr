require "compress/deflate"
require "./mime_magic/*"

# Tells the mime type of the files by the leading bytes of their data (aka
# magic numbers): the media files (i.e. the photos and videos taken by the
# cameras, including the raw ones), as well as the archives, documents,
# fonts, executables and alike.
#
# ```
# require "mime_magic"
#
# MimeMagic.from_data?(Bytes[0xFF, 0xD8, 0xFF, 0xE0]) # => "image/jpeg"
# ```
module MimeMagic
  extend self

  # The number of the leading bytes `.from_data?` reads from an `IO` by
  # default, telling the mime type of the most of the files.
  HEADER_BYTESIZE = 4096

  # The least number of the leading bytes `.from_data?` can be asked to read
  # from an `IO`, telling the mime type of the files by their magic numbers,
  # but not by the structures following them (i.e. the entries of ZIP).
  MIN_HEADER_BYTESIZE = 16

  # Returned by the detectors telling the format, but not its mime type (i.e.
  # the ISO base media files of the unknown brands), so that the data is left
  # untold, rather than mistaken for the formats of the detectors following.
  private record UntoldType

  # Detectors of the formats, tried in order (the first one telling the mime
  # type wins): the more specific (and the faster) ones first, the heuristic
  # ones (i.e. of the text formats) last.
  private DETECTORS = {
    # First, the size of the leading box (or atom) coming first, which the
    # magic numbers might match otherwise (i.e. `\0\0\x01\0` of ICO, for
    # a 256 bytes long box)
    ->iso_bmff_type(Bytes),
    ->mp4_segment_type(Bytes),
    ->quicktime_type(Bytes),
    # Before the magic numbers, led by the size of its header (i.e.
    # `\xFF\xF1\0\0` of AAC, for a 61951 bytes long one)
    ->safetensors_type(Bytes),
    ->png_type(Bytes),
    # Before the magic numbers, sharing its leading bytes with CUR
    ->lotus123_type(Bytes),
    ->jpeg_type(Bytes),
    # Before the magic numbers, sharing its leading bytes with TIFF
    ->raw_tiff_type(Bytes),
    ->magic_number_type(Bytes),
    # After the magic numbers, being told by 2 bytes (and the following ones)
    ->mpeg_audio_type(Bytes),
    ->compress_type(Bytes),
    ->sqlite_type(Bytes),
    ->offset_magic_number_type(Bytes),
    ->gimp_type(Bytes),
    ->gameboy_type(Bytes),
    ->genesis_type(Bytes),
    ->pfb_type(Bytes),
    ->stuffit_type(Bytes),
    ->chunk_type(Bytes),
    ->wave64_type(Bytes),
    ->pcapng_type(Bytes),
    ->vdi_type(Bytes),
    ->matroska_type(Bytes),
    ->ogg_type(Bytes),
    ->zip_type(Bytes),
    ->ole_type(Bytes),
    ->tar_type(Bytes),
    ->bmp_type(Bytes),
    ->sgi_type(Bytes),
    ->xwd_type(Bytes),
    ->pcx_type(Bytes),
    ->lha_type(Bytes),
    ->git_pack_type(Bytes),
    ->bplist_type(Bytes),
    ->asar_type(Bytes),
    ->flif_type(Bytes),
    ->farbfeld_type(Bytes),
    ->mie_type(Bytes),
    ->outlook_type(Bytes),
    ->registry_hive_type(Bytes),
    ->shapefile_type(Bytes),
    ->arj_type(Bytes),
    ->icon_type(Bytes),
    ->id3_type(Bytes),
    ->jpeg2000_type(Bytes),
    ->ac3_type(Bytes),
    ->annex_b_type(Bytes),
    ->windows_executable_type(Bytes),
    ->elf_type(Bytes),
    ->cafebabe_type(Bytes),
    ->dalvik_executable_type(Bytes),
    ->python_bytecode_type(Bytes),
    ->frame_compression_type(Bytes),
    ->font_type(Bytes),
    ->pkcs_type(Bytes),
    ->dwg_type(Bytes),
    ->wordperfect_type(Bytes),
    ->tzif_type(Bytes),
    ->dbf_type(Bytes),
    ->marc_type(Bytes),
    ->framemaker_type(Bytes),
    ->mpeg_ts_type(Bytes),
    # Before the text formats, being led by ASCII characters
    ->orc_type(Bytes),
    ->encrypted_parquet_type(Bytes),
    ->lzma_type(Bytes),
    # After the structured formats, being told by 2 bytes only
    ->binary_cpio_type(Bytes),
    ->markup_type(Bytes),
    ->utf16_markup_type(Bytes),
    ->shebang_type(Bytes),
    ->leading_line_type(Bytes),
    ->ini_type(Bytes),
    ->tex_type(Bytes),
    ->sylk_type(Bytes),
    ->diff_type(Bytes),
    ->stl_type(Bytes),
    ->webvtt_type(Bytes),
    ->subrip_type(Bytes),
    ->mbox_type(Bytes),
    ->email_type(Bytes),
    ->xbm_type(Bytes),
    ->netpbm_type(Bytes),
    # Late, being led by 2 letters only
    ->apple_driver_map_type(Bytes),
    # Last, its header might follow some other data
    ->pdf_type(Bytes),
  }

  # Returns the mime type of the file formats (i.e. the images, camera raws,
  # videos and audio, as well as the archives, documents or executables),
  # told by the leading bytes of their *data*, or `nil` if it can't be told.
  #
  # The more of the data is given, the more accurate it is: the magic numbers
  # tell the most of the formats within the first 16 bytes, while telling
  # the others takes the structures following them (i.e. the entries of ZIP
  # telling OOXML or APK apart, the directory of the OLE compound files, the
  # root element of XML), lying anywhere within the data. The work it takes
  # grows with the data given only as far as these structures go.
  #
  # ```
  # MimeMagic.from_data?(Bytes[0xFF, 0xD8, 0xFF, 0xE0]) # => "image/jpeg"
  # MimeMagic.from_data?("P6\n640 480\n255\n".to_slice) # => "image/x-portable-pixmap"
  # ```
  #
  # NOTE: It's a best guess, since the shorter magic numbers (i.e. `MZ`
  # of the executables) might match the data of other formats now and then.
  def from_data?(data : Bytes) : String?
    DETECTORS.find_value do |detector|
      value = detector.call(data)
      # Ending early, the format being told, but not its mime type
      return if value.is_a?(UntoldType)
      value
    end
  end

  # Returns the mime type of the file formats, told by up to *limit* of the
  # leading bytes read from the given *io* (at least `MIN_HEADER_BYTESIZE`),
  # or `nil` if it can't be told. See `.from_data?(data : Bytes)`.
  #
  # ```
  # File.open("IMG_0001.CR2") do |file|
  #   MimeMagic.from_data?(file) # => "image/x-canon-cr2"
  # end
  # ```
  #
  # NOTE: Reads (and so consumes) up to *limit* bytes from the *io*, which
  # needs to be rewound afterwards, if it's to be read from the start again.
  def from_data?(io : IO, limit : Int32 = HEADER_BYTESIZE) : String?
    if limit < MIN_HEADER_BYTESIZE
      raise ArgumentError.new("Limit must be at least #{MIN_HEADER_BYTESIZE} bytes (got #{limit})")
    end

    if limit <= HEADER_BYTESIZE
      # Read onto the stack, sparing the allocation in the most common case
      buffer = uninitialized UInt8[HEADER_BYTESIZE]
      bytes = read_header(io, buffer.to_slice[0, limit])
    else
      # Grown as read, so that no more than the data read is allocated for,
      # rather than the whole *limit*
      data = IO::Memory.new
      IO.copy(io, data, limit)
      bytes = data.to_slice
    end
    from_data?(bytes)
  end

  # Reads the leading bytes from the *io* into the *buffer*, returning the
  # part of it read into.
  private def read_header(io : IO, buffer : Bytes) : Bytes
    size = 0
    # `IO#read` might return fewer bytes than asked for (i.e. reading from
    # a socket or a pipe), with 0 meaning the end of the data
    while size < buffer.size && (count = io.read(buffer + size)) > 0
      size += count
    end
    buffer[0, size]
  end
end
