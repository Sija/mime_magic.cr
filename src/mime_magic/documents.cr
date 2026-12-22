module MimeMagic
  # Leading bytes of the TrueType fonts: the version 1.0 ones, and the Apple
  # (`true`) ones.
  private TRUETYPE_MAGIC_NUMBERS = {Bytes[0x00, 0x01, 0x00, 0x00], "true".to_slice}

  # Major versions of the Embedded OpenType fonts (1 and 2), at the offset 10,
  # little-endian (as all of their header), following the minor one (0, 1 or
  # 2 per the spec, but not always so in the wild).
  private EOT_MAJOR_VERSIONS = {Bytes[0x01, 0x00], Bytes[0x02, 0x00]}

  # Versions of the AutoCAD drawings (DWG), following the leading `AC`.
  private DWG_VERSIONS = {
    "1.2\0", "1.3\0", "1.40", "1.50", "2.10", "2.21", "2.22",
    "1001", "1002", "1003", "1004", "1006", "1009", "1012", "1013",
    "1014", "1015", "1018", "1021", "1024", "1027", "1032", "1035",
  }.map(&.to_slice)

  # Object identifier (DER) of the PKCS #7 content types, followed by the
  # last arc: 1 (data) or 2 (signed data).
  private PKCS7_OID = Bytes[0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07]

  # Types of the dBase tables, by their first byte.
  private DBF_TYPES = Bytes[
    0x02, 0x03, 0x04, 0x05, 0x30, 0x31, 0x32, 0x42, 0x62, 0x7B, 0x82,
    0x83, 0x87, 0x8A, 0x8B, 0x8E, 0xB3, 0xCB, 0xE5, 0xF4, 0xF5, 0xFB,
  ]

  # Returns the mime type of the TrueType fonts, told by the number of their
  # tables (being at most 256, its first byte is 0), and the tag of the first
  # one (being 4 printable ASCII characters, i.e. `OS/2` or `cmap`), and of
  # the Embedded OpenType ones, told by their version and the `LP` magic.
  private def font_type(data : Bytes) : String?
    return "font/ttf" if truetype?(data)
    return unless match?(data, "LP".to_slice, 34) && data[10, 2]?.in?(EOT_MAJOR_VERSIONS)

    "application/vnd.ms-fontobject"
  end

  # Whether the *data* is of the TrueType fonts, see `font_type`.
  private def truetype?(data : Bytes) : Bool
    return false unless data[0, 4]?.in?(TRUETYPE_MAGIC_NUMBERS) && data[4]? == 0
    # The search range following the number of the tables being 16 times the
    # power of 2 told by the entry selector (as in the real fonts, even when
    # off the number of the tables)
    return false unless (selector = uint16_be(data, 8)) && selector < 16 && uint16_be(data, 6) == 16 << selector

    !!data[12, 4]?.try(&.all?(&.in?(0x20..0x7E)))
  end

  # Leading bytes of the PostScript Type 1 fonts (the binary ones, PFB), at
  # the offset 6, following the header of their leading segment (`0x80` and
  # the ASCII segment type, followed by its length).
  private PFB_MAGIC_NUMBERS = {"%!PS-AdobeFont", "%PS-AdobeFont-1.", "%!FontType1"}.map(&.to_slice)

  # Returns the mime type of the PostScript Type 1 fonts (the binary ones),
  # see `PFB_MAGIC_NUMBERS`.
  private def pfb_type(data : Bytes) : String?
    return unless match?(data, "\x80\x01".to_slice)

    "font/x-postscript-pfb" if PFB_MAGIC_NUMBERS.any? { |magic| match?(data, magic, 6) }
  end

  # Returns the mime type of PDF, the `%PDF-` header of which might follow
  # some other data (within the first 1024 bytes), see the PDF spec,
  # appendix H.
  private def pdf_type(data : Bytes) : String?
    "application/pdf" if index_of(data[0, Math.min(data.size, 1024)], "%PDF-".to_slice)
  end

  # Leading bytes of the X.509 certificate contents (DER): the version (3, by
  # far the most common), followed by the tag of the serial number.
  private X509_VERSION = Bytes[0xA0, 0x03, 0x02, 0x01, 0x02, 0x02]

  # Returns the mime type of the DER-encoded PKCS #7 signatures (signed data),
  # X.509 certificates, told by their version (see `X509_VERSION`), leading
  # the nested SEQUENCE, and PKCS #12 archives, the outer SEQUENCE of the
  # latter (with the long form of the length) followed by the version (3) and
  # the SEQUENCE of the PKCS #7 content, see RFC 7292.
  private def pkcs_type(data : Bytes) : String?
    return unless offset = der_sequence_content(data, 0)
    return "application/pkcs7-signature" if match?(data, PKCS7_OID, offset) && data[offset + PKCS7_OID.size]? == 2
    if (contents = der_sequence_content(data, offset)) && match?(data, X509_VERSION, contents)
      return "application/pkix-cert"
    end
    return unless match?(data, "\x02\x01\x03".to_slice, offset)
    return unless offset = der_sequence_content(data, offset + 3)

    "application/pkcs12" if match?(data, PKCS7_OID, offset) && data[offset + PKCS7_OID.size]?.in?(1, 2)
  end

  # Returns the offset of the content of the DER SEQUENCE at the *offset*,
  # with the long form of the length (or the indefinite one), or `nil` if
  # it's not one.
  private def der_sequence_content(data : Bytes, offset : Int32) : Int32?
    return unless data[offset]? == 0x30 && (length = data[offset + 1]?)
    # Of the short form (below 128 bytes)
    return offset + 2 if length < 0x80
    return unless length <= 0x84

    offset + 2 + (length & 0x7F)
  end

  # Returns the mime type of the AutoCAD drawings, by their version.
  private def dwg_type(data : Bytes) : String?
    return unless match?(data, "AC".to_slice) && (version = data[2, 4]?)

    "image/vnd.dwg" if version.in?(DWG_VERSIONS)
  end

  # Returns the mime type of the WordPerfect documents, by their magic
  # number, product type (1) and file type (10).
  private def wordperfect_type(data : Bytes) : String?
    return unless match?(data, "\xFFWPC".to_slice) && data[8]? == 1 && data[9]? == 10

    "application/vnd.wordperfect"
  end

  # Returns the mime type of the Time Zone Information Format files, by
  # their magic number, version (NUL, 2 or 3) and the number of the local
  # time types (`typecnt`, never 0).
  private def tzif_type(data : Bytes) : String?
    return unless match?(data, "TZif".to_slice) && data[4]?.in?(0, '2'.ord, '3'.ord)
    return unless (types = uint32_be(data, 36)) && types > 0

    "application/tzif"
  end

  # Whether the reserved bytes of the dBase table *header* are 0, and the size
  # of the header (its fields included, and the terminator) and of the
  # records are plausible.
  private def dbf_header_layout?(header : Bytes) : Bool
    return false unless header[12] == 0 && header[13] == 0 && header[30] == 0 && header[31] == 0

    (uint16_le(header, 8) || 0) >= 33 && (uint16_le(header, 10) || 0) > 0
  end

  # Returns the mime type of the dBase tables, told by their type, the date
  # of the last update (its month and day), the layout of their header (see
  # `dbf_header_layout?`), and the flags (production MDX, or the Visual
  # FoxPro ones).
  private def dbf_type(data : Bytes) : String?
    return unless (header = data[0, 68]?) && header[0].in?(DBF_TYPES)
    return unless header[2].in?(1..12) && header[3].in?(1..31) && dbf_header_layout?(header)

    max_flags = header[0].in?(0x30..0x32) ? 0x07 : 0x01
    "application/vnd.dbf" if header[28] <= max_flags
  end

  # Versions of the Lotus 1-2-3 files of the longer BOF record.
  private LOTUS_VERSIONS = {0x1000_u16, 0x1002_u16, 0x1003_u16, 0x1005_u16, 0x8001_u16, 0x8007_u16}

  # Returns the mime type of the Lotus 1-2-3 spreadsheets, by their version
  # (and the following fields).
  private def lotus123_type(data : Bytes) : String?
    return unless (version = uint32_be(data, 0)) && data.size > 20

    case version
    when 0x00000200
      # Of 1-2-3 1A, Symphony and 1-2-3 2.x (WK1)
      "application/vnd.lotus-1-2-3" if uint16_le(data, 4).try(&.in?(0x0404..0x0406))
    when 0x00001A00
      # Of WK3, WK4, 97 and Millennium, and the formatting data, followed
      # by the character set (LMBCS)
      "application/vnd.lotus-1-2-3" if uint16_le(data, 4).try(&.in?(LOTUS_VERSIONS)) && data[20].in?(1..31)
    end
  end

  # Returns the mime type of the MARC 21 records, told by their leader (its
  # length being 5 digits, and the fixed `4500` at the offset 20), and the
  # field terminator.
  private def marc_type(data : Bytes) : String?
    return unless (length = data[0, 5]?) && length.all?(&.unsafe_chr.ascii_number?)
    return unless match?(data, "4500".to_slice, 20)

    "application/marc" if data[0, Math.min(data.size, 2048)].includes?(0x1E)
  end

  # Application IDs of the GeoPackage databases (1.2 onward, and the earlier
  # 1.0 and 1.1 ones), in the header of the SQLite database.
  private GEOPACKAGE_APPLICATION_IDS = {"GPKG".to_slice, "GP10".to_slice, "GP11".to_slice}

  # Returns the mime type of the SQLite databases, and the GeoPackage ones
  # among them, told by the application ID (at the offset 68) of the header.
  private def sqlite_type(data : Bytes) : String?
    return unless match?(data, "SQLite format 3\0".to_slice)

    if data[68, 4]?.in?(GEOPACKAGE_APPLICATION_IDS)
      return "application/geopackage+sqlite3"
    end
    "application/vnd.sqlite3"
  end

  # Returns the mime type of the Apple binary property lists, and the Safari
  # web archives being ones, told by their `WebMainResource` key (found within
  # the first 512 bytes).
  private def bplist_type(data : Bytes) : String?
    return unless match?(data, "bplist00".to_slice)

    if index_of(data[0, Math.min(data.size, 512)], "WebMainResource".to_slice)
      return "application/x-webarchive"
    end
    "application/x-bplist"
  end

  # Returns the mime type of the Adobe FrameMaker documents (and books),
  # containing a NUL byte (within the first 512 bytes), unlike the text.
  private def framemaker_type(data : Bytes) : String?
    return unless match?(data, "<MakerFile".to_slice) || match?(data, "<MakerDictionary".to_slice) ||
                  match_ignoring_case?(data, "<BOOKFILE".to_slice)

    "application/vnd.framemaker" if data[0, Math.min(data.size, 512)].includes?(0)
  end

  # Byte order magics of the pcapng section header block, in either byte
  # order (`0x1A2B3C4D`).
  private PCAPNG_BYTE_ORDER_MAGICS = {"\x4D\x3C\x2B\x1A".to_slice, "\x1A\x2B\x3C\x4D".to_slice}

  # Returns the mime type of the pcapng captures, told by the type of their
  # leading block (the section header one, `0x0A0D0D0A`), and the byte order
  # magic following its length.
  private def pcapng_type(data : Bytes) : String?
    return unless match?(data, "\n\r\r\n".to_slice)

    "application/x-pcapng" if data[8, 4]?.in?(PCAPNG_BYTE_ORDER_MAGICS)
  end

  # Returns the mime type of the Apache ORC files, told by their leading
  # `ORC`, followed by the (binary) data of their first stripe, containing
  # a control character within the first 64 bytes, unlike the text.
  private def orc_type(data : Bytes) : String?
    return unless match?(data, "ORC".to_slice)

    "application/x-orc" if data[3, Math.min(data.size, 64) - 3]?.try(&.any? { |byte| control_byte?(byte) })
  end

  # Returns the mime type of the Parquet files with the encrypted footer (the
  # other ones being told by their magic number), told by their leading
  # `PARE`, followed by the (binary) data, containing a NUL byte within the
  # first 64 bytes, unlike the text (i.e. `PARENT`).
  private def encrypted_parquet_type(data : Bytes) : String?
    "application/vnd.apache.parquet" if match?(data, "PARE".to_slice) && data[0, Math.min(data.size, 64)].includes?(0)
  end

  # Returns the mime type of the MIE files, told by their leading group
  # (`0MIE`), following the sync byte, the format (of either byte order), the
  # size of the tag name, and of the data.
  private def mie_type(data : Bytes) : String?
    "application/x-mie" if data[0]? == 0x7E && data[1]?.in?(0x10, 0x18) && data[2]? == 4 && match?(data, "0MIE".to_slice, 4)
  end

  # Returns the mime type of the Outlook data files (i.e. PST and OST), told
  # by their magic number and the client one (following the checksum).
  private def outlook_type(data : Bytes) : String?
    return unless match?(data, "!BDN".to_slice)

    "application/vnd.ms-outlook" if data[8, 2]?.in?("SM".to_slice, "SO".to_slice, "AB".to_slice)
  end

  # Returns the mime type of the Windows registry hives, told by their magic
  # number and the major version (1), at the offset 20.
  private def registry_hive_type(data : Bytes) : String?
    "application/x-ms-registry-hive" if match?(data, "regf".to_slice) && uint32_le(data, 20) == 1
  end

  # Leading bytes of the ESRI shapefiles: their code (9994), followed by the
  # 5 unused fields.
  private SHAPEFILE_MAGIC = Bytes[0x00, 0x00, 0x27, 0x0A] + Bytes.new(20)

  # Returns the mime type of the ESRI shapefiles, told by their code and
  # version (1000), and of their indexes, sharing the header, told apart by
  # the first record following it: the offset of the one in the shapefile (50
  # words), rather than its number (1, or 0 by some of the writers), unless
  # empty (being 50 words long).
  private def shapefile_type(data : Bytes) : String?
    return unless match?(data, SHAPEFILE_MAGIC) && uint32_le(data, 28) == 1000
    return "application/vnd.shp" if uint32_be(data, 24) == 50
    return unless record = uint32_be(data, 100)

    record == 50 ? "application/vnd.shx" : "application/vnd.shp"
  end

  # Whether the *byte* is an ASCII control character (other than whitespace).
  private def control_byte?(byte : UInt8) : Bool
    (byte < 0x20 || byte == 0x7F) && !byte.unsafe_chr.ascii_whitespace?
  end

  # The size of the header of the safetensors files, at most (100 MB), per
  # their spec.
  private MAX_SAFETENSORS_HEADER_SIZE = 100_000_000

  # Returns the mime type of the safetensors files, told by the size of their
  # header (8 bytes long, little-endian, up to `MAX_SAFETENSORS_HEADER_SIZE`)
  # and the header itself, being a JSON object (i.e. `{"__metadata__":...`).
  private def safetensors_type(data : Bytes) : String?
    return unless (size = uint32_le(data, 0)) && size.in?(2..MAX_SAFETENSORS_HEADER_SIZE)
    return unless uint32_le(data, 4) == 0 && data[8]? == '{'.ord
    # Followed by the leading key (or the end of the empty object), past the
    # whitespace (if any), within the header
    header = data[9, Math.min(size.to_i - 1, data.size - 9)]
    return unless byte = header.find { |byte| !byte.unsafe_chr.ascii_whitespace? }

    "application/x-safetensors" if byte.in?('"'.ord, '}'.ord)
  end
end
