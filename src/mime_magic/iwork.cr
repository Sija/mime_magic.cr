module MimeMagic
  # Returns the mime type of the iWork documents, told by the root object of
  # their (stored) `Index/Document.iwa` *entry*, its data being led by the
  # header (0, and the size, 3 bytes long) of a Snappy chunk, the leading
  # literal of which has the `ArchiveInfo` message (preceded by its size): the
  # identifier (1), and the `MessageInfo` led by the type of the object, being
  # 10000 for Pages, and 1 for both Keynote and Numbers, told apart by the
  # first field of the object following it (the show, or the sheets).
  private def iwork_type(entry : ZipEntry) : String?
    return unless entry.method.zero? && entry.data[0]? == 0

    iwork_root_type(snappy_literal(entry.data + Math.min(entry.data.size, 4)) || return)
  end

  # Returns the mime type told by the root object leading the given *literal*,
  # see `iwork_type`.
  private def iwork_root_type(literal : Bytes) : String?
    return unless (info = varint(literal, 0)) && match?(literal, "\x08\x01\x12".to_slice, info[1])
    return unless message = varint(literal, info[1] + 3)
    return unless literal[message[1]]? == 0x08 && (type = varint(literal, message[1] + 1))

    case type[0]
    when 10_000 then "application/vnd.apple.pages"
    when 1
      case literal[info[0] + info[1]]?
      when 0x12 then "application/vnd.apple.keynote"
      when 0x0A then "application/vnd.apple.numbers"
      end
    end
  end

  # Returns the literal leading the Snappy compressed *data* (as far as it's
  # found), following its uncompressed size, or `nil` if it's not led by one.
  private def snappy_literal(data : Bytes) : Bytes?
    return unless (uncompressed = varint(data, 0)) && (tag = data[uncompressed[1]]?)
    return unless tag & 0x03 == 0

    # Its size (less 1), the ones of 60 and above being the number of the
    # bytes (less 59) it's told by
    offset = uncompressed[1] + 1
    size = (tag >> 2).to_i64
    if size >= 60
      return unless bytes = data[offset, size.to_i - 59]?
      offset += bytes.size
      size = bytes.reverse_each.reduce(0_i64) { |sum, byte| (sum << 8) | byte }
    end
    data[offset, Math.min(size + 1, data.size - offset).to_i]
  end
end
