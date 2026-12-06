module MimeMagic
  # Name of the entry listing the content types of the Office Open XML parts.
  private OOXML_CONTENT_TYPES_ENTRY = "[Content_Types].xml".to_slice

  # Leading entries of the Office Open XML documents (the first one being
  # one of them), the latter being directories.
  private OOXML_LEADING_ENTRIES = {
    OOXML_CONTENT_TYPES_ENTRY, "_rels/".to_slice, "docProps/".to_slice,
    "customXml/".to_slice, "[trash]/".to_slice,
  }

  # Mime types of the Office Open XML documents, by the directory of their
  # main part.
  private OOXML_TYPES = {
    {"word/".to_slice, "application/vnd.openxmlformats-officedocument.wordprocessingml.document"},
    {"xl/".to_slice, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"},
    {"ppt/".to_slice, "application/vnd.openxmlformats-officedocument.presentationml.presentation"},
    {"visio/".to_slice, "application/vnd.ms-visio.drawing.main+xml"},
  }

  # Mime types of the Office Open XML documents (the templates, slideshows
  # and the macro-enabled ones included), and alike, by the content type of
  # their main part, as listed by their `[Content_Types].xml` entry
  # (ignoring its case).
  private OOXML_CONTENT_TYPES = [
    {"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml".to_slice, "application/vnd.openxmlformats-officedocument.wordprocessingml.document"},
    {"application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml".to_slice, "application/vnd.openxmlformats-officedocument.wordprocessingml.template"},
    {"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml".to_slice, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"},
    {"application/vnd.openxmlformats-officedocument.spreadsheetml.template.main+xml".to_slice, "application/vnd.openxmlformats-officedocument.spreadsheetml.template"},
    {"application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml".to_slice, "application/vnd.openxmlformats-officedocument.presentationml.presentation"},
    {"application/vnd.openxmlformats-officedocument.presentationml.template.main+xml".to_slice, "application/vnd.openxmlformats-officedocument.presentationml.template"},
    {"application/vnd.openxmlformats-officedocument.presentationml.slideshow.main+xml".to_slice, "application/vnd.openxmlformats-officedocument.presentationml.slideshow"},
    {"application/vnd.ms-word.document.macroEnabled.main+xml".to_slice, "application/vnd.ms-word.document.macroEnabled.12"},
    {"application/vnd.ms-word.template.macroEnabledTemplate.main+xml".to_slice, "application/vnd.ms-word.template.macroEnabled.12"},
    {"application/vnd.ms-excel.sheet.macroEnabled.main+xml".to_slice, "application/vnd.ms-excel.sheet.macroEnabled.12"},
    {"application/vnd.ms-excel.template.macroEnabled.main+xml".to_slice, "application/vnd.ms-excel.template.macroEnabled.12"},
    {"application/vnd.ms-excel.addin.macroEnabled.main+xml".to_slice, "application/vnd.ms-excel.addin.macroEnabled.12"},
    {"application/vnd.ms-powerpoint.presentation.macroEnabled.main+xml".to_slice, "application/vnd.ms-powerpoint.presentation.macroEnabled.12"},
    {"application/vnd.ms-powerpoint.template.macroEnabled.main+xml".to_slice, "application/vnd.ms-powerpoint.template.macroEnabled.12"},
    {"application/vnd.ms-powerpoint.slideshow.macroEnabled.main+xml".to_slice, "application/vnd.ms-powerpoint.slideshow.macroEnabled.12"},
    {"application/vnd.ms-powerpoint.addin.macroEnabled.main+xml".to_slice, "application/vnd.ms-powerpoint.addin.macroEnabled.12"},
    {"application/vnd.ms-excel.sheet.binary.macroEnabled.main".to_slice, "application/vnd.ms-excel.sheet.binary.macroEnabled.12"},
    {"application/vnd.ms-visio.drawing.main+xml".to_slice, "application/vnd.ms-visio.drawing.main+xml"},
    {"application/vnd.ms-visio.template.main+xml".to_slice, "application/vnd.ms-visio.template.main+xml"},
    {"application/vnd.ms-visio.stencil.main+xml".to_slice, "application/vnd.ms-visio.stencil.main+xml"},
    {"application/vnd.ms-visio.drawing.macroEnabled.main+xml".to_slice, "application/vnd.ms-visio.drawing.macroEnabled.main+xml"},
    {"application/vnd.ms-visio.template.macroEnabled.main+xml".to_slice, "application/vnd.ms-visio.template.macroEnabled.main+xml"},
    {"application/vnd.ms-visio.stencil.macroEnabled.main+xml".to_slice, "application/vnd.ms-visio.stencil.macroEnabled.main+xml"},
    {"application/vnd.ms-package.3dmanufacturing-3dmodel+xml".to_slice, "model/3mf"},
  ]

  # The size of the (uncompressed) `[Content_Types].xml` looked into, at most.
  private MAX_OOXML_CONTENT_TYPES_SIZE = 64 * 1024

  # Returns the mime type of the Office Open XML documents, told by the
  # content type of their main part, listed by the given `[Content_Types].xml`
  # *entry* (as far as it's found), see `OOXML_CONTENT_TYPES`.
  private def ooxml_main_type(entry : ZipEntry) : String?
    xml =
      case entry.method
      when 0 then entry.data[0, Math.min(entry.data.size, MAX_OOXML_CONTENT_TYPES_SIZE)]
      when 8 then inflate(entry.data, MAX_OOXML_CONTENT_TYPES_SIZE)
      else
        return
      end

    offset = 0
    while offset = index_of(xml, "ContentType".to_slice, offset)
      offset += "ContentType".bytesize
      next unless value = attribute_value(xml + offset)

      OOXML_CONTENT_TYPES.each do |(content_type, type)|
        return type if value.size == content_type.size && match_ignoring_case?(value, content_type)
      end
    end
  end

  # The length of the XML attribute values `attribute_value` looks for, at
  # most, so that the ones not terminated aren't searched through as a whole.
  private MAX_ATTRIBUTE_VALUE_BYTESIZE = 256

  # Returns the value of the XML attribute, the name of which precedes the
  # *data*, or `nil` if it's malformed, cut short, or longer than
  # `MAX_ATTRIBUTE_VALUE_BYTESIZE`.
  private def attribute_value(data : Bytes) : Bytes?
    data = strip_leading_whitespace(data)
    return unless data[0]? == '='.ord

    data = strip_leading_whitespace(data + 1)
    return unless (quote = data[0]?) && quote.in?('"'.ord, '\''.ord)

    value = data[1, Math.min(data.size - 1, MAX_ATTRIBUTE_VALUE_BYTESIZE + 1)]
    (size = value.index(quote)) && value[0, size]
  end

  # Returns the mime type of the Office Open XML documents, told by the
  # *name* of the entry lying in the directory of their main part.
  private def ooxml_type(name : Bytes) : String?
    OOXML_TYPES.find_value do |(directory, type)|
      type if match?(name, directory)
    end
  end

  # Whether the given *name* of the leading entry is the one of the Office
  # Open XML documents.
  private def ooxml_leading_entry?(name : Bytes) : Bool
    OOXML_LEADING_ENTRIES.any? do |entry|
      entry[-1] == '/'.ord ? match?(name, entry) : name == entry
    end
  end
end
