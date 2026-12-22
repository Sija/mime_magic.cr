module MimeMagic
  # Leading bytes of the OLE compound files (i.e. of the legacy MS Office).
  private OLE_MAGIC = Bytes[0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]

  # Size of the OLE compound file directory entries.
  private OLE_DIRECTORY_ENTRY_SIZE = 128

  # Mime types of the OLE compound files, by the CLSID of their root storage
  # (as stored, the first 3 fields being little-endian).
  private OLE_CLSIDS = {
    # Word 97-2003 and 6.0-7.0 documents, and Word pictures
    Bytes[0x06, 0x09, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/msword",
    Bytes[0x00, 0x09, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/msword",
    Bytes[0x07, 0x09, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/msword",
    # Excel 97-2003 and 5.0-95 workbooks
    Bytes[0x20, 0x08, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/vnd.ms-excel",
    Bytes[0x10, 0x08, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/vnd.ms-excel",
    # PowerPoint 97-2003 and 95 presentations
    Bytes[0x10, 0x8D, 0x81, 0x64, 0x9B, 0x4F, 0xCF, 0x11, 0x86, 0xEA, 0x00, 0xAA, 0x00, 0xB9, 0x29, 0xE8] => "application/vnd.ms-powerpoint",
    Bytes[0x70, 0xAE, 0x7B, 0xEA, 0x3B, 0xFB, 0xCD, 0x11, 0xA9, 0x03, 0x00, 0xAA, 0x00, 0x51, 0x0E, 0xA3] => "application/vnd.ms-powerpoint",
    Bytes[0x01, 0x12, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/vnd.ms-publisher",
    Bytes[0x0B, 0x0D, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/vnd.ms-outlook",
    Bytes[0x84, 0x10, 0x0C, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/x-msi",
    # Visio 2000-2002 and 2003-2010 drawings, and Project plans
    Bytes[0x13, 0x1A, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/vnd.visio",
    Bytes[0x14, 0x1A, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46] => "application/vnd.visio",
    Bytes[0x3A, 0x8F, 0xB7, 0x74, 0xC8, 0xC8, 0xD1, 0x11, 0xBE, 0x11, 0x00, 0xC0, 0x4F, 0xB6, 0xFA, 0xF1] => "application/vnd.ms-project",
  }

  # Mime types of the OLE compound files, by the name of the (distinctive)
  # streams in their directory, encoded as stored there (UTF-16LE).
  private OLE_STREAM_TYPES = {
    "WordDocument"            => "application/msword",
    "Workbook"                => "application/vnd.ms-excel",
    "Book"                    => "application/vnd.ms-excel",
    "PowerPoint Document"     => "application/vnd.ms-powerpoint",
    "__properties_version1.0" => "application/vnd.ms-outlook",
    "VisioDocument"           => "application/vnd.visio",
  }.to_h { |name, type| {name.encode("UTF-16LE"), type} }

  # Mime types of the OLE compound files, by the leading bytes of their
  # first sector (following the header, which takes up the whole sector),
  # being usually the main stream: the
  # FIB identifier of Word (97-2003, and 6.0-95), the BOF records of Excel
  # (BIFF8 and BIFF5), and the records of PowerPoint.
  private OLE_FIRST_SECTOR_TYPES = {
    {Bytes[0xEC, 0xA5], "application/msword"},
    {Bytes[0xDC, 0xA5], "application/msword"},
    {Bytes[0x09, 0x08, 0x10, 0x00, 0x00, 0x06, 0x05, 0x00], "application/vnd.ms-excel"},
    {Bytes[0x09, 0x08, 0x08, 0x00, 0x00, 0x05, 0x05, 0x00], "application/vnd.ms-excel"},
    {Bytes[0xA0, 0x46, 0x1D, 0xF0], "application/vnd.ms-powerpoint"},
    {Bytes[0x00, 0x6E, 0x1E, 0xF0], "application/vnd.ms-powerpoint"},
    {Bytes[0x0F, 0x00, 0xE8, 0x03], "application/vnd.ms-powerpoint"},
  }

  # Returns the mime type of the OLE compound files (i.e. of the legacy
  # MS Office), told by the CLSID of their root storage, or the names of the
  # streams in their directory (its first sector, if found within the
  # *data*), or the leading bytes of their first sector. Told as the generic
  # compound file otherwise.
  private def ole_type(data : Bytes) : String?
    return unless match?(data, OLE_MAGIC)

    sector_size = ole_sector_size(data)
    ole_directory_type(data, sector_size) ||
      OLE_FIRST_SECTOR_TYPES.find { |(magic, _)| match?(data, magic, sector_size) }.try(&.last) ||
      "application/x-ole-storage"
  end

  # Returns the size of the sectors of the OLE compound file, being 512 bytes
  # (version 3), or 4096 (version 4), told by its sector shift (9 or 12).
  private def ole_sector_size(data : Bytes) : Int32
    uint16_le(data, 30) == 12 ? 4096 : 512
  end

  # Returns the mime type told by the first sector of the OLE compound file
  # directory: by the CLSID of the root storage (its first entry), or by the
  # names of the streams.
  private def ole_directory_type(data : Bytes, sector_size : Int32) : String?
    return unless sector = uint32_le(data, 48)

    # Following the header, which takes up the whole first sector
    offset = (sector.to_i64 + 1) * sector_size
    return if offset >= data.size

    directory = data[offset.to_i, Math.min(sector_size, data.size - offset.to_i)]
    if (clsid = directory[80, 16]?) && (type = OLE_CLSIDS[clsid]?)
      return type
    end
    ole_stream_type(directory)
  end

  # Returns the mime type told by the names of the streams in the given
  # *directory* entries, see `OLE_STREAM_TYPES`.
  private def ole_stream_type(directory : Bytes) : String?
    0.step(to: directory.size - OLE_DIRECTORY_ENTRY_SIZE, by: OLE_DIRECTORY_ENTRY_SIZE) do |offset|
      entry = directory[offset, OLE_DIRECTORY_ENTRY_SIZE]

      # The name being NUL-terminated, told by its size in bytes
      next unless (name_size = uint16_le(entry, 64)) && name_size.in?(2..64)

      if type = OLE_STREAM_TYPES[entry[0, name_size - 2]]?
        return type
      end
    end
  end
end
