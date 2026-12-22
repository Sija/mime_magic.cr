module MimeMagic
  # Leading bytes of the ZIP local file header.
  private ZIP_LOCAL_FILE_HEADER = "PK\x03\x04".to_slice

  # Leading bytes of the ZIP archives other than the ones starting with the
  # local file header: the empty ones (end of central directory record),
  # and the spanned ones, by their marker.
  private ZIP_MAGIC_NUMBERS = {"PK\x05\x06".to_slice, "PK\x07\x08".to_slice, "PK00".to_slice}

  # Valid mime type (`type/subtype`), see RFC 6838, section 4.2.
  private MIME_TYPE_REGEX = /\A[a-z0-9][a-z0-9!#$&^_.+-]{0,126}\/[a-z0-9][a-z0-9!#$&^_.+-]{0,126}\z/i

  # Mime types of the ZIP-based formats, by the name of an entry telling
  # them apart.
  private ZIP_ENTRY_TYPES = {
    "AndroidManifest.xml".to_slice => "application/vnd.android.package-archive",
    "classes.dex".to_slice         => "application/vnd.android.package-archive",
    "resources.arsc".to_slice      => "application/vnd.android.package-archive",
    # Zipped KML, being `doc.kml` by convention
    "doc.kml".to_slice => "application/vnd.google-earth.kmz",
    # 3D Manufacturing Format, by its model part
    "3D/3dmodel.model".to_slice => "model/3mf",
    # XPS documents, by their fixed document sequence part
    "FixedDocumentSequence.fdseq".to_slice => "application/vnd.ms-xpsdocument",
    # Firefox extensions, by their signature
    "META-INF/mozilla.rsa".to_slice => "application/x-xpinstall",
  }

  # Returns the mime type of ZIP and the ZIP-based formats (i.e. OpenDocument,
  # Office Open XML, EPUB, JAR or APK), told by the entries found within the
  # *data*.
  private def zip_type(data : Bytes) : String?
    # i.e. `PK00PK\x03\x04`, the marker of the spanned archives
    data += 4 if match?(data, "PK00".to_slice) && match?(data, ZIP_LOCAL_FILE_HEADER, 4)
    return zip_contents_type(data) || "application/zip" if match?(data, ZIP_LOCAL_FILE_HEADER)

    "application/zip" if data[0, 4]?.in?(ZIP_MAGIC_NUMBERS)
  end

  # Returns the mime type of the ZIP-based formats, told by their entries.
  private def zip_contents_type(data : Bytes) : String?
    first_name = nil
    office_type = nil
    # The executable JARs, by the `0xCAFE` extra field of their leading entry,
    # told as such unless a later entry tells otherwise (i.e. of APK)
    executable_jar = false
    # Each looked into once, so that no more than two entries are uncompressed
    content_types_found = pass_found = false
    # Told as such unless led by the entries of the documents or the Java archives
    ios_app = false

    each_zip_entry(data) do |entry|
      name = entry.name
      if first_name.nil?
        first_name = name
        executable_jar = uint16_le(entry.extra, 0) == 0xCAFE
        type = zip_leading_entry_type(name, entry.content)
        return type if type
      end
      office_type ||= ooxml_type(name)
      if type = ZIP_ENTRY_TYPES[name]? || zip_entry_content_type(entry, content_types_found, pass_found)
        return type
      end
      ios_app ||= ios_app_entry?(name)
      content_types_found ||= name == OOXML_CONTENT_TYPES_ENTRY
      pass_found ||= name == PASS_ENTRY
    end
    return unless first_name

    if office_type && (ooxml_leading_entry?(first_name) || ooxml_type(first_name))
      return office_type
    end
    java_or_ios_type(first_name, executable_jar, ios_app)
  end

  # Returns the mime type of the Java archives, told by the name of their
  # leading entry (or being *executable_jar*), or of the iOS apps. The manifest
  # leads the former only, unlike its directory, leading some of the latter too.
  private def java_or_ios_type(first_name : Bytes, executable_jar : Bool, ios_app : Bool) : String?
    return "application/java-archive" if executable_jar || first_name == "META-INF/MANIFEST.MF".to_slice
    return "application/x-ios-app" if ios_app

    "application/java-archive" if first_name == "META-INF/".to_slice
  end

  # Whether the given *name* of the ZIP entry is the one of the iOS apps (IPA),
  # lying in the app bundle directly within their payload (i.e.
  # `Payload/Example.app/`).
  private def ios_app_entry?(name : Bytes) : Bool
    return false unless match?(name, "Payload/".to_slice)

    name += "Payload/".bytesize
    size = name.index('/'.ord.to_u8)
    !!size && size > ".app".bytesize && match?(name, ".app".to_slice, size - ".app".bytesize)
  end

  # Returns the mime type told by the content of the given *entry* of the
  # ZIP-based formats: the content types of the Office Open XML ones, or the
  # definition of the Apple Wallet passes (each unless already found), or the
  # document of the iWork ones.
  private def zip_entry_content_type(entry : ZipEntry, content_types_found : Bool, pass_found : Bool) : String?
    case entry.name
    when OOXML_CONTENT_TYPES_ENTRY     then ooxml_main_type(entry) unless content_types_found
    when PASS_ENTRY                    then pass_type(entry) unless pass_found
    when "Index/Document.iwa".to_slice then iwork_type(entry)
    end
  end

  # Name of the ZIP entry defining the Apple Wallet pass.
  private PASS_ENTRY = "pass.json".to_slice

  # Key of the identifier of the Apple Wallet pass type.
  private PASS_TYPE_KEY = %("passTypeIdentifier").to_slice

  # Returns the mime type of the Apple Wallet passes, told by the identifier
  # of the pass type (i.e. `"passTypeIdentifier": "pass.com.example"`, always
  # led by `pass.`), required within their `pass.json` *entry* (as far as
  # it's found). The other entries required (`manifest.json` and `signature`)
  # aren't looked for, as they often lie past the leading bytes, following
  # the images.
  private def pass_type(entry : ZipEntry) : String?
    return unless json = zip_entry_text(entry)

    offset = 0
    while offset = index_of(json, PASS_TYPE_KEY, offset)
      offset += PASS_TYPE_KEY.size
      value = strip_leading_whitespace(json + offset)
      next unless value[0]? == ':'.ord

      return "application/vnd.apple.pkpass" if match?(strip_leading_whitespace(value + 1), %("pass.).to_slice)
    end
  end

  # The size of the (uncompressed) content of the ZIP entries looked into, at
  # most.
  private MAX_ZIP_ENTRY_TEXT_SIZE = 64 * 1024

  # Returns the leading (up to `MAX_ZIP_ENTRY_TEXT_SIZE`) bytes of the content
  # of the *entry*, as far as it's found, or `nil` if it's neither stored nor
  # deflated. The stored ones end at the next local file header at the latest,
  # as the streamed ones are followed by the rest of the archive.
  private def zip_entry_text(entry : ZipEntry) : Bytes?
    case entry.method
    when 0
      text = entry.data[0, Math.min(entry.data.size, MAX_ZIP_ENTRY_TEXT_SIZE)]
      text[0, index_of(text, ZIP_LOCAL_FILE_HEADER) || text.size]
    when 8
      inflate(entry.data, MAX_ZIP_ENTRY_TEXT_SIZE)
    end
  end

  # Extensions of the USD layers, leading the USDZ packages.
  private USD_EXTENSIONS = {".usd".to_slice, ".usda".to_slice, ".usdc".to_slice}

  # Returns the mime type told by the leading entry of the ZIP-based formats:
  # the (stored) `mimetype` one of OpenDocument, EPUB and alike, telling it
  # (i.e. `application/vnd.oasis.opendocument.text`), or the USD layer of
  # USDZ.
  private def zip_leading_entry_type(name : Bytes, content : Bytes?) : String?
    if USD_EXTENSIONS.any? do |extension|
         name.size > extension.size && match?(name, extension, name.size - extension.size)
       end
      return "model/vnd.usdz+zip"
    end
    # Being a mime type (up to 255 characters long), followed by whitespace
    # (i.e. a line terminator), if anything
    return unless name == "mimetype".to_slice && content && content.size <= 256

    type = String.new(content).strip
    type if type.ascii_only? && type.matches?(MIME_TYPE_REGEX)
  end

  # The number of the ZIP entries `each_zip_entry` yields at most, the ones
  # telling the ZIP-based formats apart leading them (i.e. `mimetype`, or
  # `[Content_Types].xml`), so that the archives of many (i.e. empty) entries
  # aren't walked through as a whole.
  private MAX_ZIP_ENTRIES = 1024

  # The ZIP entry: its name, extra field, compression method, and data (as
  # compressed), as far as it's found, *whole* or not (as are the streamed
  # ones, their data being followed by the rest of the archive).
  private record ZipEntry, name : Bytes, extra : Bytes, method : UInt16, data : Bytes, whole : Bool do
    # Returns the content, if stored uncompressed and found as a whole.
    def content : Bytes?
      data if method.zero? && whole
    end
  end

  # Yields the ZIP entries, by their local file headers, following each other
  # within the *data* (up to `MAX_ZIP_ENTRIES`).
  private def each_zip_entry(data : Bytes, & : ZipEntry ->) : Nil
    offset = 0

    MAX_ZIP_ENTRIES.times do
      return unless match?(data, ZIP_LOCAL_FILE_HEADER, offset)
      return unless (flags = uint16_le(data, offset + 6)) && (method = uint16_le(data, offset + 8))
      return unless compressed_size = uint32_le(data, offset + 18)
      return unless (name_size = uint16_le(data, offset + 26)) && (extra_size = uint16_le(data, offset + 28))
      return unless name = data[offset + 30, name_size]?
      return unless extra = data[offset + 30 + name_size, extra_size]?

      content_offset = offset + 30 + name_size + extra_size
      content, whole = zip_entry_data(data + content_offset, compressed_size, flags)

      yield ZipEntry.new(name, extra, method, content, whole)

      offset = next_zip_entry_offset(data, content_offset, compressed_size, flags) || return
    end
  end

  # Returns the data of the ZIP entry the *rest* of the archive starts with,
  # as far as it's found, and whether it is as a whole, see `ZipEntry`.
  private def zip_entry_data(rest : Bytes, compressed_size : UInt32, flags : UInt16) : {Bytes, Bool}
    streamed = flags.bit(3) == 1 && compressed_size.zero?
    return {rest, false} if streamed || compressed_size > rest.size

    {rest[0, compressed_size.to_i], true}
  end

  # Returns the offset of the local file header following the content
  # (starting at the *offset*), or `nil` if it lies past the *data*. Its
  # size being told by the data descriptor (following it) instead, when
  # so flagged, it's searched for.
  private def next_zip_entry_offset(data : Bytes, offset : Int32, compressed_size : UInt32, flags : UInt16) : Int32?
    return streamed_zip_entry_end(data, offset) if flags.bit(3) == 1 && compressed_size.zero?
    return if compressed_size > data.size - offset

    offset + compressed_size.to_i
  end

  # Returns the offset of the local file header following the content of
  # the streamed ZIP entry (starting at the *offset*), told by the data
  # descriptor preceding it, its compressed size matching the content's,
  # so the local file headers within the content (i.e. of an archive stored
  # in it) are skipped, or `nil` if none is found within the *data*.
  private def streamed_zip_entry_end(data : Bytes, offset : Int32) : Int32?
    header = offset
    while header = index_of(data, ZIP_LOCAL_FILE_HEADER, header)
      return header if zip_data_descriptor?(data, offset, header)
      header += 1
    end
  end

  # Sizes of the ZIP data descriptors: the CRC-32 followed by the compressed
  # and uncompressed sizes (4 or 8 bytes long each, the latter of ZIP64),
  # with or without the leading signature.
  private ZIP_DATA_DESCRIPTOR_SIZES = {12, 16, 20, 24}

  # Whether the data descriptor of the streamed ZIP entry, the content of
  # which starts at the *offset*, precedes the local file header at the
  # *header* offset, its compressed size being the one of the content.
  private def zip_data_descriptor?(data : Bytes, offset : Int32, header : Int32) : Bool
    ZIP_DATA_DESCRIPTOR_SIZES.any? do |size|
      next false unless (start = header - size) >= offset

      signed = size.in?(16, 24)
      next false if signed && !match?(data, "PK\x07\x08".to_slice, start)

      # Following the signature (if any) and the CRC-32
      size_offset = start + (signed ? 8 : 4)
      next false unless uint32_le(data, size_offset) == start - offset
      # ...the high half of the ZIP64 one being 0, as the content lies within the *data*
      size < 20 || uint32_le(data, size_offset + 4) == 0
    end
  end

  # Magics of the tar archives (at the offset 257): POSIX (`ustar`, followed
  # by NUL and the version, `00`), unlike the words containing it (i.e.
  # `mustard`)...
  private TAR_MAGICS = {"ustar\0".to_slice}

  # ...and GNU, followed by 2 spaces and NUL instead.
  private GNU_TAR_MAGIC = "ustar  \0".to_slice

  # Returns the mime type of the tar archives, told by the `ustar` magic
  # (of the POSIX and GNU ones), or by the checksum of the leading header
  # (of the older ones), being either the unsigned or the signed sum of its
  # bytes, with the checksum field itself as spaces.
  private def tar_type(data : Bytes) : String?
    return unless header = data[0, 512]?
    return "application/x-tar" if header[257, 8]?.try { |magic| magic[0, 6]?.in?(TAR_MAGICS) || magic == GNU_TAR_MAGIC }
    return unless checksum = tar_octal(header[148, 8])

    unsigned = signed = 0_i64
    header.each_with_index do |byte, index|
      byte = ' '.ord.to_u8 if index.in?(148...156)
      unsigned += byte
      signed += byte.to_i8!
    end
    "application/x-tar" if checksum.in?(unsigned, signed)
  end

  # Returns the octal number of the tar header *field* (padded with spaces
  # and NULs, on either side), or `nil` if it's empty or malformed.
  private def tar_octal(field : Bytes) : Int64?
    return unless start = field.index { |byte| !tar_padding?(byte) }

    number = 0_i64
    digits = field + start
    digits.each_with_index do |byte, index|
      if byte.in?('0'.ord..'7'.ord)
        number = number * 8 + (byte - '0'.ord)
      elsif tar_padding?(byte)
        return unless digits[index..].all? { |padding| tar_padding?(padding) }
        break
      else
        return
      end
    end
    number
  end

  # Whether the *byte* pads the tar header fields: a space or NUL.
  private def tar_padding?(byte : UInt8) : Bool
    byte.in?(' '.ord, 0)
  end

  # Returns the mime type of the Git packfiles, told by their magic number
  # (`PACK`) and version (2 or 3), telling them apart from the Doom and Quake
  # ones, sharing it (followed by a little-endian offset instead).
  private def git_pack_type(data : Bytes) : String?
    "application/x-git" if match?(data, "PACK".to_slice) && uint32_be(data, 4).in?(2, 3)
  end

  # Returns the mime type of the Electron archives (ASAR), told by the sizes
  # leading them (as of Chromium's Pickle: 4, followed by the ones of the
  # header, its payload and the JSON string, each within the previous one),
  # and the JSON header itself, led by the `files` key.
  private def asar_type(data : Bytes) : String?
    return unless uint32_le(data, 0) == 4 && match?(data, %({"files":).to_slice, 16)
    return unless (header = uint32_le(data, 4)) && (payload = uint32_le(data, 8)) && (json = uint32_le(data, 12))

    "application/x-asar" if header > payload && payload > json
  end

  # Returns the mime type of the Apple disk images (and alike) led by the
  # driver descriptor map (`ER`), told by its block size, being a multiple
  # of 512 (up to 3584 bytes).
  private def apple_driver_map_type(data : Bytes) : String?
    return unless match?(data, "ER".to_slice) && (block_size = uint16_be(data, 2)) && block_size > 0

    "application/x-apple-diskimage" if block_size & 0xF1FF == 0
  end

  # Returns the mime type of the LHA (LZH) archives, told by the method of
  # their leading header, i.e. `-lh5-` or `-lzs-`, following its size and
  # checksum.
  private def lha_type(data : Bytes) : String?
    return unless (method = data[2, 5]?) && match?(method, "-l".to_slice) && method[4] == '-'.ord
    return unless method[2].in?('h'.ord, 'z'.ord) && method[3].unsafe_chr.ascii_alphanumeric?

    "application/x-lha"
  end

  # Returns the mime type of the ARJ archives, told by their magic number
  # (`0xEA60`), the size of their basic header (up to 2600 bytes), the size
  # of its first part (at least 30 bytes), and the type of the file it
  # describes (2, the main header).
  private def arj_type(data : Bytes) : String?
    return unless uint16_le(data, 0) == 0xEA60 && (size = uint16_le(data, 2)) && size.in?(1..2600)
    return unless (first_size = data[4]?) && first_size >= 30

    "application/x-arj" if data[0x0A]? == 2
  end

  # Returns the mime type of Zstandard and LZ4 (in its frame format, or the
  # legacy one), told by the magic number of their leading frame, skipping
  # the skippable ones within the *data*. Being shared by both, they tell
  # neither, when only they are found.
  private def frame_compression_type(data : Bytes) : String?
    offset = 0

    while magic = uint32_le(data, offset)
      case magic
      when 0xFD2FB522..0xFD2FB528
        return "application/zstd"
      when 0x184C2102, 0x184C2103
        return "application/x-lz4"
      when 0x184D2204
        return "application/x-lz4" if lz4_frame_descriptor?(data, offset + 4)
        return
      when 0x184D2A50..0x184D2A5F
        return unless size = uint32_le(data, offset + 4)
        # Lying past the *data*, its size checked against the bytes left
        return if size.to_i64 + 8 > data.size - offset
        offset += 8 + size.to_i
      else
        return
      end
    end
  end

  # Whether the LZ4 frame descriptor at the *offset* is valid: its version
  # being 01, the reserved bits cleared, and the block maximum size defined
  # (4 to 7). Told as valid, when cut short before it.
  private def lz4_frame_descriptor?(data : Bytes, offset : Int32) : Bool
    return true unless (flags = data[offset]?) && (block = data[offset + 1]?)

    flags & 0b11000010 == 0b01000000 &&
      block & 0b10001111 == 0 &&
      (block >> 4) >= 4
  end

  # Signature of the VirtualBox disk images (VDI), at the offset 64.
  private VDI_SIGNATURE = "\x7F\x10\xDA\xBE".to_slice

  # Returns the mime type of the VirtualBox disk images (VDI), told by their
  # leading banner (i.e. `<<< Oracle VM VirtualBox Disk Image >>>`, varying
  # by the vendor) and the signature following it.
  private def vdi_type(data : Bytes) : String?
    "application/x-vdi-disk" if match?(data, "<<< ".to_slice) && match?(data, VDI_SIGNATURE, 64)
  end

  # Returns the mime type of the raw LZMA compressed data (`.lzma`, lacking
  # a magic number), told by its header: the default properties (`0x5D`),
  # the size of the dictionary (2^n or 2^n + 2^(n-1), of 4 KiB at least, as
  # written by the LZMA SDK and XZ Utils), the uncompressed size (unknown,
  # all its bits being set, or below 2^56), and the leading byte of the
  # compressed data (always 0).
  private def lzma_type(data : Bytes) : String?
    return unless data[0]? == 0x5D && (dictionary = uint32_le(data, 1)) && dictionary >= 4096
    return unless lzma_dictionary_size?(dictionary) && (size = data[5, 8]?) && data[13]? == 0

    # Unknown (streamed), or not
    "application/x-lzma" if size.all?(0xFF) || size[7].zero?
  end

  # Whether the given *size* of the LZMA dictionary is 2^n or 2^n + 2^(n-1),
  # being 1 or 3 shifted left.
  private def lzma_dictionary_size?(size : UInt32) : Bool
    (size >> size.trailing_zeros_count).in?(1, 3)
  end

  # Leading signatures of the older StuffIt archives (i.e. `SIT!`), followed
  # by `rLau` at the offset 10.
  private STUFFIT_SIGNATURES = {
    "SIT!", "ST46", "ST50", "ST60", "ST65", "STin", "STi2", "STi3", "STi4",
  }.map(&.to_slice)

  # Returns the mime type of the older StuffIt archives, told by their leading
  # signature and `rLau` following it.
  private def stuffit_type(data : Bytes) : String?
    "application/x-stuffit" if match?(data, "rLau".to_slice, 10) && data[0, 4]?.in?(STUFFIT_SIGNATURES)
  end

  # Returns the mime type of the Unix `compress` (LZW) data, told by its magic
  # number followed by the flags: the maximum code size (9 to 16 bits) and
  # the reserved bits (being 0).
  private def compress_type(data : Bytes) : String?
    return unless match?(data, "\x1F\x9D".to_slice)
    return "application/x-compress" unless flags = data[2]?

    "application/x-compress" if flags & 0x60 == 0 && (flags & 0x1F).in?(9..16)
  end

  # File types of the cpio archive members (`c_mode & 0o170000`): FIFO,
  # character device, directory, block device, regular file, symbolic link
  # and socket.
  private CPIO_FILE_TYPES = {0o010000, 0o020000, 0o040000, 0o060000, 0o100000, 0o120000, 0o140000}

  # The length of the names of the cpio archive members at most (their
  # terminator included).
  private MAX_CPIO_NAME_SIZE = 4096

  # Returns the mime type of the cpio archives of the (old) binary format, told
  # by their magic number (`0o070707`, telling the byte order of the header,
  # 26 bytes long) and their leading member (see `binary_cpio_member?`), the
  # magic number alone being short enough to match the data of other formats
  # now and then (i.e. the timestamps of M2TS), hence checked after them.
  private def binary_cpio_type(data : Bytes) : String?
    return unless header = data[0, 26]?

    format =
      case header[0, 2]
      when "\xC7\x71".to_slice then IO::ByteFormat::LittleEndian
      when "\x71\xC7".to_slice then IO::ByteFormat::BigEndian
      else
        return
      end
    "application/x-cpio" if binary_cpio_member?(data, header, format)
  end

  # Whether the leading member of the binary cpio archive (its *header* read
  # in the given byte *format*) is valid, as far as it's found: the size of
  # its name (its terminator following it), and either the trailer of the
  # empty archives (`TRAILER!!!`), or the file type and the number of the
  # links (at least 1) of a member, followed by the header of the next one
  # (past its name and data, each padded to 2 bytes).
  private def binary_cpio_member?(data : Bytes, header : Bytes, format) : Bool
    name_size = cpio_field(header, 20, format)
    return false unless name_size.in?(1..MAX_CPIO_NAME_SIZE)
    return false if data[26 + name_size - 1]?.try(&.!= 0)

    mode = cpio_field(header, 6, format)
    return match?(data, "TRAILER!!!\0".to_slice, 26) if mode.zero?
    return false unless (mode & 0o170000).in?(CPIO_FILE_TYPES) && cpio_field(header, 12, format) > 0

    # Its size being 2 words, the high one first
    size = (cpio_field(header, 22, format).to_i64 << 16) | cpio_field(header, 24, format)
    following = 26_i64 + name_size + (name_size & 1) + size + (size & 1)
    following > data.size - 2 || data[following.to_i, 2] == header[0, 2]
  end

  # Returns the 16-bit field of the binary cpio *header* at the *offset*, in
  # the given byte *format*.
  private def cpio_field(header : Bytes, offset : Int32, format) : Int32
    format.decode(UInt16, header[offset, 2]).to_i
  end
end
