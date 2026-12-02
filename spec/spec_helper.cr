require "spec"
require "../src/mime_magic"

# Builders of the (minimal) sample data of the formats having some structure.
module Samples
  extend self

  # Returns the ZIP local file header of the entry of the given *name*,
  # followed by its (stored) *content*.
  def zip_entry(name : String, content : String = "", *, extra : String = "", flags : Int32 = 0, compressed_size : Int32? = nil) : String
    String.build do |io|
      io << "PK\x03\x04\x14\0"
      io.write_bytes(flags.to_u16, IO::ByteFormat::LittleEndian)
      io << "\0\0" << "\0\0\0\0" << "\0\0\0\0"
      io.write_bytes((compressed_size || content.bytesize).to_u32, IO::ByteFormat::LittleEndian)
      io.write_bytes(content.bytesize.to_u32, IO::ByteFormat::LittleEndian)
      io.write_bytes(name.bytesize.to_u16, IO::ByteFormat::LittleEndian)
      io.write_bytes(extra.bytesize.to_u16, IO::ByteFormat::LittleEndian)
      io << name << extra << content
    end
  end

  # Returns the ZIP local file header of the entry of the given *name*,
  # followed by its deflated *content*.
  def deflated_zip_entry(name : String, content : String) : Bytes
    io = IO::Memory.new
    Compress::Deflate::Writer.open(io, &.print(content))
    entry = zip_entry(name, String.new(io.to_slice)).to_slice.dup
    # Its compression method
    entry[8] = 8
    entry
  end

  # Returns the `[Content_Types].xml` of the Office Open XML document with
  # the main part of the given content *type*.
  def content_types(type : String) : String
    %(<?xml version="1.0"?><Types><Default Extension="xml" ContentType="application/xml"/>) +
      %(<Override PartName="/main.xml" ContentType="#{type}"/></Types>)
  end

  # Returns the TIFF image of the given (`LONG`) *tags*, followed by the
  # *maker* (its `Make` tag), in the given byte *format*.
  def tiff(tags : Hash(Int32, Int32), maker : String, format : IO::ByteFormat = IO::ByteFormat::LittleEndian) : Bytes
    tags = tags.merge({271 => 8 + 2 + (tags.size + 1) * 12 + 4}).to_a.sort!
    io = IO::Memory.new
    io << (format == IO::ByteFormat::LittleEndian ? "II*\0" : "MM\0*")
    io.write_bytes(8_u32, format)
    io.write_bytes(tags.size.to_u16, format)
    tags.each do |(tag, value)|
      io.write_bytes(tag.to_u16, format)
      io.write_bytes(4_u16, format)
      io.write_bytes(1_u32, format)
      io.write_bytes(value.to_u32, format)
    end
    io << "\0\0\0\0" << maker << '\0'
    io.to_slice
  end

  # Returns the ZIP data descriptor of the streamed entry, the content of
  # which is *size* bytes long, with or without the *signature*, and the
  # sizes 8 bytes long, if *zip64*.
  def zip_data_descriptor(size : Int32, *, signature : Bool = true, zip64 : Bool = false) : String
    String.build do |io|
      io << "PK\x07\x08" if signature
      io << "\0\0\0\0"
      2.times do
        zip64 ? io.write_bytes(size.to_u64, IO::ByteFormat::LittleEndian) : io.write_bytes(size.to_u32, IO::ByteFormat::LittleEndian)
      end
    end
  end

  # Returns the OLE compound file with the root storage of the given *clsid*,
  # and the *streams* of the given names, in its directory starting at the
  # given *sector*, or with the *first_sector* content (following the header).
  def ole_file(clsid : Bytes = Bytes.new(16), streams : Array(String) = [] of String, *, sector : Int32 = 0, first_sector : Bytes? = nil) : Bytes
    data = Bytes.new(512 * 2)
    Bytes[0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1].copy_to(data)
    IO::ByteFormat::LittleEndian.encode(9_u16, data + 30)
    IO::ByteFormat::LittleEndian.encode(sector.to_u32, data + 48)

    if first_sector
      first_sector.copy_to(data + 512)
    else
      (["Root Entry"] + streams).each_with_index do |name, index|
        entry = data + 512 + index * 128
        name.encode("UTF-16LE").copy_to(entry)
        IO::ByteFormat::LittleEndian.encode((name.size * 2 + 2).to_u16, entry + 64)
      end
      clsid.copy_to(data + 512 + 80)
    end
    data
  end

  # Returns the tar header (512 bytes long) of the member of the given
  # *name*, with the `ustar` magic, or only with the (valid) checksum.
  def tar_header(name : String, *, ustar : Bool = true) : Bytes
    header = Bytes.new(512)
    name.to_slice.copy_to(header)
    "0000644\0".to_slice.copy_to(header + 100)
    "00000000005\0".to_slice.copy_to(header + 124)
    "ustar\0".to_slice.copy_to(header + 257) if ustar
    # The checksum field itself counted as spaces
    checksum = header.sum(0) + 8 * ' '.ord
    "#{checksum.to_s(8).rjust(6, '0')}\0 ".to_slice.copy_to(header + 148)
    header
  end

  # Returns the data of the given *size*, with the *byte* at each of the
  # given *offsets*.
  def with_bytes_at(size : Int32, byte : UInt8, offsets : Enumerable(Int32)) : Bytes
    Bytes.new(size).tap do |data|
      offsets.each { |offset| data[offset] = byte }
    end
  end

  # Returns the header (26 bytes long) of a member of the cpio archive of the
  # (old) binary format, followed by its *name* (and its terminator, padded
  # to 2 bytes), in the given byte *format*, of the given *mode* and data
  # *size* (its data not included).
  def binary_cpio_header(name : String, *, mode : Int32 = 0o100644, size : Int32 = 0, format : IO::ByteFormat = IO::ByteFormat::LittleEndian) : Bytes
    io = IO::Memory.new
    {0o070707, 0, 0, mode, 0, 0, 1, 0, 0, 0, name.bytesize + 1, size >> 16, size & 0xFFFF}.each do |value|
      io.write_bytes(value.to_u16, format)
    end
    io << name << '\0'
    io << '\0' if name.bytesize.even?
    io.to_slice
  end

  # Returns the *count* MPEG transport stream packets of the given size (188,
  # or 192 with the leading timestamp), led by the sync byte (`0x47`), and
  # carrying the payload only (the adaptation field control being `0b01`).
  def ts_packets(packet_size : Int32, count : Int32) : Bytes
    Bytes.new(packet_size * count).tap do |data|
      count.times do |index|
        start = packet_size - 188 + index * packet_size
        data[start] = 0x47
        data[start + 3] = 0x10
      end
    end
  end
end
