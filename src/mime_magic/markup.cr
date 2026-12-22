module MimeMagic
  # Mime types of the XML formats, by the (local) name of their root element,
  # along with the namespace it needs to be of, if any (for the generic names),
  # see also `XML_VERSIONED_NAMESPACES`.
  private XML_ROOT_TYPES = {
    "svg"                    => {"image/svg+xml", nil},
    "rss"                    => {"application/rss+xml", nil},
    "feed"                   => {"application/atom+xml", "http://www.w3.org/2005/Atom"},
    "kml"                    => {"application/vnd.google-earth.kml+xml", nil},
    "gpx"                    => {"application/gpx+xml", nil},
    "TrainingCenterDatabase" => {"application/vnd.garmin.tcx+xml", nil},
    "COLLADA"                => {"model/vnd.collada+xml", nil},
    "X3D"                    => {"model/x3d+xml", nil},
    "xliff"                  => {"application/xliff+xml", nil},
    "xfdf"                   => {"application/xfdf", nil},
    "amf"                    => {"application/x-amf", nil},
    "Ontology"               => {"application/owl+xml", "http://www.w3.org/2002/07/owl#"},
    "model"                  => {"application/vnd.ms-package.3dmanufacturing-3dmodel+xml", "http://schemas.microsoft.com/3dmanufacturing/core/"},
    "bom"                    => {"application/vnd.cyclonedx+xml", "http://cyclonedx.org/schema/bom/"},
    "tt"                     => {"application/ttml+xml", "http://www.w3.org/ns/ttml"},
    "MPD"                    => {"application/dash+xml", "urn:mpeg:dash:schema:mpd:"},
    "smil"                   => {"application/smil+xml", nil},
    "playlist"               => {"application/xspf+xml", "http://xspf.org/ns/0/"},
    "stylesheet"             => {"application/xslt+xml", "http://www.w3.org/1999/XSL/Transform"},
    "transform"              => {"application/xslt+xml", "http://www.w3.org/1999/XSL/Transform"},
    "math"                   => {"application/mathml+xml", "http://www.w3.org/1998/Math/MathML"},
    "RDF"                    => {"application/rdf+xml", "http://www.w3.org/1999/02/22-rdf-syntax-ns#"},
    "opml"                   => {"text/x-opml", nil},
    "score-partwise"         => {"application/vnd.recordare.musicxml+xml", nil},
    "score-timewise"         => {"application/vnd.recordare.musicxml+xml", nil},
    "osm"                    => {"application/vnd.openstreetmap.data+xml", nil},
    "FictionBook"            => {"application/x-fictionbook+xml", nil},
    # SOAP 1.2, the 1.1 one having no mime type of its own
    "Envelope"   => {"application/soap+xml", "http://www.w3.org/2003/05/soap-envelope"},
    "package"    => {"application/oebps-package+xml", "http://www.idpf.org/2007/opf"},
    "TEI"        => {"application/tei+xml", "http://www.tei-c.org/ns/1.0"},
    "sbml"       => {"application/sbml+xml", nil},
    "speak"      => {"application/ssml+xml", "http://www.w3.org/2001/10/synthesis"},
    "vxml"       => {"application/voicexml+xml", nil},
    "ink"        => {"application/inkml+xml", "http://www.w3.org/2003/InkML"},
    "metalink"   => {"application/metalink4+xml", "urn:ietf:params:xml:ns:metalink"},
    "mets"       => {"application/mets+xml", "http://www.loc.gov/METS/"},
    "mods"       => {"application/mods+xml", "http://www.loc.gov/mods/v3"},
    "collection" => {"application/marcxml+xml", "http://www.loc.gov/MARC21/slim"},
    "record"     => {"application/marcxml+xml", "http://www.loc.gov/MARC21/slim"},
    "sparql"     => {"application/sparql-results+xml", "http://www.w3.org/2005/sparql-results#"},
    "jnlp"       => {"application/x-java-jnlp-file", nil},
    "nzb"        => {"application/x-nzb", nil},
    # Translations of Qt
    "TS" => {"text/vnd.trolltech.linguist", nil},
  }

  # The ones of the namespaces of the `XML_ROOT_TYPES` followed by the version
  # of the format, hence matched by their leading part, unlike the others.
  private XML_VERSIONED_NAMESPACES = {
    "http://schemas.microsoft.com/3dmanufacturing/core/",
    "http://cyclonedx.org/schema/bom/",
    "urn:mpeg:dash:schema:mpd:",
    "http://www.loc.gov/METS/",
  }

  # Names of the (leading) HTML elements, lowercased.
  private HTML_ELEMENTS = {
    "html", "head", "body", "script", "iframe", "h1", "div", "font",
    "table", "a", "style", "title", "b", "br", "p",
  }

  # Namespace of XHTML.
  private XHTML_NAMESPACE = "http://www.w3.org/1999/xhtml"

  # Returns the mime type of the markup formats: XML (i.e. SVG, RSS or KML),
  # told by its root element, HTML (and XHTML), told by its doctype or the
  # leading element, and PHP, told by its leading processing instruction.
  # The leading UTF-8 byte order mark, whitespace, XML declaration, processing
  # instructions, comments and doctype are skipped.
  #
  # NOTE: The ones with the root element past the *data* (i.e. following
  # a longer comment) are told as XML, if declared as such, or left untold.
  private def markup_type(data : Bytes) : String?
    data = strip_leading_whitespace(data)

    return unless data[0]? == '<'.ord
    return "text/x-php" if php?(data)

    xml = match_ignoring_case?(data, "<?xml".to_slice)
    offset = 0
    while offset = data.index('<'.ord.to_u8, offset)
      tag = data + offset
      case
      when match?(tag, "<!--".to_slice)
        # Skipping the comment, which might contain other tags
        break unless offset = index_of(data, "-->".to_slice, offset)
      when match_ignoring_case?(tag, "<!DOCTYPE".to_slice)
        if type = doctype_type(tag)
          return type
        end
        offset += 1
      when tag[1]?.in?('?'.ord, '!'.ord)
        offset += 1
      else
        return root_element_type(tag, xml)
      end
    end
    "application/xml" if xml
  end

  # The number of the leading characters of the markup encoded as UTF-16,
  # narrowed to bytes at most, see `utf16_markup_type`.
  private MAX_UTF16_MARKUP_CHARACTERS = 16384

  # Returns the mime type of the markup formats encoded as UTF-16 (in either
  # byte order, told by the byte order mark), see `markup_type`. Its leading
  # characters are narrowed to bytes, up to the first non-ASCII one (and up
  # to `MAX_UTF16_MARKUP_CHARACTERS`), as the markup itself is.
  private def utf16_markup_type(data : Bytes) : String?
    low_byte =
      case data[0, 2]?
      when "\xFF\xFE".to_slice then 0
      when "\xFE\xFF".to_slice then 1
      else
        return
      end

    characters = data + 2
    count = Math.min(characters.size // 2, MAX_UTF16_MARKUP_CHARACTERS)

    # Counted first, so that no more than these are allocated for
    size = (0...count).index do |index|
      byte = characters[index * 2 + low_byte]
      characters[index * 2 + 1 - low_byte] != 0 || byte >= 0x80
    end || count
    return if size.zero?

    narrowed = Bytes.new(size) do |index|
      characters[index * 2 + low_byte]
    end
    markup_type(narrowed)
  end

  # Whether the *data* starts with the PHP processing instruction, i.e.
  # `<?php` or the short `<? `.
  private def php?(data : Bytes) : Bool
    return true if match_ignoring_case?(data, "<?php".to_slice)

    match?(data, "<?".to_slice) &&
      !!data[2]?.try(&.unsafe_chr.ascii_whitespace?)
  end

  # Returns the mime type told by the given doctype *tag*: HTML or SVG.
  private def doctype_type(tag : Bytes) : String?
    name = element_name(strip_leading_whitespace(tag + "<!DOCTYPE".size))

    case name.try(&.downcase)
    when "html" then "text/html"
    when "svg"  then "image/svg+xml"
    end
  end

  # Returns the mime type told by the root element *tag* (or the leading
  # one, of HTML): of the known XML formats (along with their namespaces,
  # if needed), HTML (or XHTML, with its namespace), or the generic XML,
  # if *xml* is declared.
  private def root_element_type(tag : Bytes, xml : Bool) : String?
    # Cut short, or not an ASCII one
    return ("application/xml" if xml) unless name = element_name(tag + 1)

    attributes = tag + 1 + name.bytesize
    # i.e. the prefixed `<svg:svg>`
    prefix, _, local_name = name.rpartition(':')

    if entry = XML_ROOT_TYPES[local_name]?
      type, namespace = entry
      return type if namespace.nil? || namespace?(attributes, prefix, namespace)
    end

    html_name = local_name.downcase
    if html_name == "html"
      return namespace?(attributes, prefix, XHTML_NAMESPACE) ? "application/xhtml+xml" : "text/html"
    end
    return "application/xml" if xml

    "text/html" if html_name.in?(HTML_ELEMENTS)
  end

  # Whether the element is of the *namespace* (or one starting with it, for the
  # `XML_VERSIONED_NAMESPACES`), as declared by its *attributes* for its
  # *prefix* (`xmlns:prefix`), or as the default one (`xmlns`), if it's empty.
  private def namespace?(attributes : Bytes, prefix : String, namespace : String) : Bool
    declaration = prefix.empty? ? "xmlns" : "xmlns:#{prefix}"

    each_attribute(attributes) do |name, value|
      next unless name == declaration.to_slice

      return value == namespace.to_slice ||
        (namespace.in?(XML_VERSIONED_NAMESPACES) && match?(value, namespace.to_slice))
    end
    false
  end

  # Yields the names and the values of the attributes (the ones having any) at
  # the start of the *data*, up to the end of the tag, or the value cut short.
  private def each_attribute(data : Bytes, & : Bytes, Bytes ->) : Nil
    loop do
      data = strip_leading_whitespace(data)
      size = data.index { |byte| byte.unsafe_chr.ascii_whitespace? || byte.in?('='.ord, '>'.ord, '/'.ord) }
      return unless size && size > 0

      name = data[0, size]
      data = strip_leading_whitespace(data + size)
      next unless data[0]? == '='.ord

      data = strip_leading_whitespace(data + 1)
      if (quote = data[0]?) && quote.in?('"'.ord, '\''.ord)
        data += 1
        return unless size = data.index(quote)

        yield name, data[0, size]
        data += size + 1
      else
        # Unquoted, as allowed by HTML
        size = data.index { |byte| byte.unsafe_chr.ascii_whitespace? || byte == '>'.ord }
        return unless size

        yield name, data[0, size]
        data += size
      end
    end
  end

  # The length of the element names `element_name` looks for, at most.
  private MAX_ELEMENT_NAME_BYTESIZE = 256

  # Returns the name of the element (or doctype) at the start of the *data*,
  # ending with whitespace, `>` or `/`, or `nil` if it's empty or not
  # terminated within the *data* (and within `MAX_ELEMENT_NAME_BYTESIZE`).
  private def element_name(data : Bytes) : String?
    data = data[0, Math.min(data.size, MAX_ELEMENT_NAME_BYTESIZE + 1)]
    size = data.index do |byte|
      byte.unsafe_chr.ascii_whitespace? || byte.in?('>'.ord, '/'.ord)
    end
    return unless size && size > 0

    # Validated as bytes, so that only the valid names are allocated for
    name = data[0, size]
    valid = name.all? do |byte|
      char = byte.unsafe_chr
      char.ascii_alphanumeric? || char.in?(':', '-', '_', '.')
    end
    String.new(name) if valid
  end
end
