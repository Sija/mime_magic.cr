module MimeMagic
  # Leading bytes of the UTF-8 byte order mark.
  private UTF8_BOM = Bytes[0xEF, 0xBB, 0xBF]

  # Whether the *data* has the given *magic* bytes at the *offset*.
  private def match?(data : Bytes, magic : Bytes, offset : Int32 = 0) : Bool
    data[offset, magic.size]? == magic
  end

  # Whether the *data* has the given (ASCII) *magic* bytes at its start,
  # ignoring the case of the ASCII letters.
  private def match_ignoring_case?(data : Bytes, magic : Bytes) : Bool
    return false if data.size < magic.size

    (0...magic.size).all? do |index|
      ascii_downcase(data[index]) == ascii_downcase(magic[index])
    end
  end

  # Returns the given *byte* lowercased, if it's an ASCII uppercase letter.
  private def ascii_downcase(byte : UInt8) : UInt8
    byte.in?('A'.ord..'Z'.ord) ? byte | 0x20 : byte
  end

  # Returns the *data* past the leading UTF-8 byte order mark, if any.
  private def skip_utf8_bom(data : Bytes) : Bytes
    match?(data, UTF8_BOM) ? data + UTF8_BOM.size : data
  end

  # Returns the *data* stripped of the leading UTF-8 byte order mark and
  # whitespace, if any.
  private def strip_leading_whitespace(data : Bytes) : Bytes
    data = skip_utf8_bom(data)
    offset = data.index { |byte| !byte.unsafe_chr.ascii_whitespace? } || data.size
    data + offset
  end

  # Returns the *data* stripped of the trailing whitespace, if any.
  private def strip_trailing_whitespace(data : Bytes) : Bytes
    data[0, (data.rindex { |byte| !byte.unsafe_chr.ascii_whitespace? } || -1) + 1]
  end

  # The number of the bytes `line_size` looks for the line terminator within,
  # the text formats told by their leading lines having them short, so that
  # the (binary) data lacking them isn't searched for it as a whole.
  private MAX_LINE_BYTESIZE = 4096

  # Returns the size of the leading line of the *data* (without its
  # *terminator*), or `nil` if it's not terminated within the *data* (and within
  # `MAX_LINE_BYTESIZE`).
  private def line_size(data : Bytes, terminator : Char = '\n') : Int32?
    data[0, Math.min(data.size, MAX_LINE_BYTESIZE)].index(terminator.ord.to_u8)
  end

  # Yields the lines of the *data* (without their `\n` or `\r\n` terminators, or
  # the given *terminator*),
  # along with their indexes, up to the last one terminated within the *data*
  # (and within `MAX_LINE_BYTESIZE`).
  private def each_line(data : Bytes, terminator : Char = '\n', & : Bytes, Int32 ->) : Nil
    index = 0
    while size = line_size(data, terminator)
      line = data[0, size]
      yield (line[-1]? == '\r'.ord ? line[0, line.size - 1] : line), index
      data += size + 1
      index += 1
    end
  end

  # Returns the first line of the *data*, see `each_line`, or `nil` if it's
  # not terminated within the *data*.
  private def first_line(data : Bytes) : Bytes?
    each_line(data) { |line| return line }
  end

  # Returns the offset of the first occurrence of the *needle* in the
  # *data*, starting at the *offset*, or `nil` if it's not found.
  private def index_of(data : Bytes, needle : Bytes, offset : Int32 = 0) : Int32?
    return if needle.empty?

    first = needle[0]
    while offset <= data.size - needle.size
      return unless index = data.index(first, offset)
      return if index > data.size - needle.size
      return index if match?(data, needle, index)
      offset = index + 1
    end
  end

  # Returns the 16-bit unsigned integer (little-endian) at the *offset* of
  # the *data*, or `nil` if it's cut short.
  private def uint16_le(data : Bytes, offset : Int32) : UInt16?
    (bytes = data[offset, 2]?) && IO::ByteFormat::LittleEndian.decode(UInt16, bytes)
  end

  # Returns the 16-bit unsigned integer (big-endian) at the *offset* of
  # the *data*, or `nil` if it's cut short.
  private def uint16_be(data : Bytes, offset : Int32) : UInt16?
    (bytes = data[offset, 2]?) && IO::ByteFormat::BigEndian.decode(UInt16, bytes)
  end

  # Returns the 32-bit unsigned integer (little-endian) at the *offset* of
  # the *data*, or `nil` if it's cut short.
  private def uint32_le(data : Bytes, offset : Int32) : UInt32?
    (bytes = data[offset, 4]?) && IO::ByteFormat::LittleEndian.decode(UInt32, bytes)
  end

  # Returns the 32-bit unsigned integer (big-endian) at the *offset* of
  # the *data*, or `nil` if it's cut short.
  private def uint32_be(data : Bytes, offset : Int32) : UInt32?
    (bytes = data[offset, 4]?) && IO::ByteFormat::BigEndian.decode(UInt32, bytes)
  end

  # Returns the variable-length integer (of up to 4 bytes) at the *offset* of
  # the *data*, and the offset following it, or `nil` if it's cut short, or
  # longer.
  private def varint(data : Bytes, offset : Int32) : {Int32, Int32}?
    value = 0
    4.times do |index|
      return unless byte = data[offset + index]?

      value |= (byte & 0x7F).to_i << (7 * index)
      return {value, offset + index + 1} if byte < 0x80
    end
  end

  # Returns up to *limit* leading bytes of the deflated *data* uncompressed,
  # as many as there are before it's cut short (or malformed).
  private def inflate(data : Bytes, limit : Int32) : Bytes
    content = IO::Memory.new
    begin
      Compress::Deflate::Reader.open(IO::Memory.new(data)) do |reader|
        IO.copy(reader, content, limit)
      end
    rescue Compress::Deflate::Error
      # Keeping the bytes uncompressed so far
    end
    content.to_slice
  end
end
