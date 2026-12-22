require "./spec_helper"

# Expects each of the given *samples* (data => mime type) to be told as such.
private def it_tells(samples : Hash, file = __FILE__, line = __LINE__)
  samples.each do |data, type|
    MimeMagic.from_data?(data.to_slice).should eq(type), file: file, line: line
  end
end

describe MimeMagic do
  describe ".from_data?" do
    it "tells the mime type of the images by the leading bytes" do
      it_tells({
        Bytes[0xFF, 0xD8, 0xFF, 0xE0]                                                 => "image/jpeg",
        "GIF87a"                                                                      => "image/gif",
        "GIF89a"                                                                      => "image/gif",
        "II*\0"                                                                       => "image/tiff",
        "MM\0*"                                                                       => "image/tiff",
        "II+\0\x08\0\0\0"                                                             => "image/tiff",
        "MM\0+\0\x08\0\0"                                                             => "image/tiff",
        "RIFF\x24\0\0\0WEBPVP8 "                                                      => "image/webp",
        Bytes[0xFF, 0x4F, 0xFF, 0x51]                                                 => "image/j2c",
        Bytes[0, 0, 0, 0x0C, 0x4A, 0x58, 0x4C, 0x20, 0x0D, 0x0A, 0x87, 0x0A]          => "image/jxl",
        Bytes[0xFF, 0x0A, 0xFA, 0x7F]                                                 => "image/jxl",
        Bytes[0, 0, 0, 0x0C, 0x4A, 0x58, 0x53, 0x20, 0x0D, 0x0A, 0x87, 0x0A]          => "image/jxs",
        "II\xBC\x01\x08\0\0\0"                                                        => "image/jxr",
        "8BPS\0\x01"                                                                  => "image/vnd.adobe.photoshop",
        "qoif\0\0\x01\0"                                                              => "image/qoi",
        "BPG\xFB\x20\0"                                                               => "image/bpg",
        Bytes[0x76, 0x2F, 0x31, 0x01, 0x02, 0, 0, 0]                                  => "image/x-exr",
        "SDPX\0\0\x20\0"                                                              => "image/dpx",
        "XPDS\0\x20\0\0"                                                              => "image/dpx",
        Bytes[0x80, 0x2A, 0x5F, 0xD7, 0, 0, 0x08, 0]                                  => "image/x-cineon",
        "#?RADIANCE\nFORMAT"                                                          => "image/vnd.radiance",
        "#?RGBE\n"                                                                    => "image/vnd.radiance",
        Bytes[0x8B, 0x4A, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]                         => "image/x-jng",
        "gimp xcf v011"                                                               => "image/x-xcf",
        "icns\0\0\x10\0"                                                              => "image/x-icns",
        "DDS \x7C\0\0\0"                                                              => "image/vnd.ms-dds",
        "AT&TFORM\0\0\x10\0DJVU"                                                      => "image/vnd.djvu",
        Bytes[0xAB, 0x4B, 0x54, 0x58, 0x20, 0x31, 0x31, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A] => "image/ktx",
        Bytes[0xAB, 0x4B, 0x54, 0x58, 0x20, 0x32, 0x30, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A] => "image/ktx2",
        Bytes[0x59, 0xA6, 0x6A, 0x95, 0, 0, 0, 0x10]                                  => "image/x-sun-raster",
        Bytes[0xD7, 0xCD, 0xC6, 0x9A, 0, 0]                                           => "image/wmf",
        Bytes[0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x10, 0x10]                         => "image/vnd.microsoft.icon",
        Bytes[0x00, 0x00, 0x02, 0x00, 0x01, 0x00, 0x20, 0x20]                         => "image/x-win-bitmap",
        # The classic Mac OS resource forks, alike (but with no images)
        Bytes[0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x2A, 0x10, 0x00, 0x00] => nil,
        Bytes[0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x10, 0x10, 0x00, 0x07] => nil,
        "#{"\0" * 36}acsp"                                                => "application/vnd.iccprofile",
        "SIMPLE  =                    T / FITS"                           => "image/fits",
        "/* XPM */\nstatic char"                                          => "image/x-xpixmap",
        "  0\nSECTION\n  2\nHEADER"                                       => "image/vnd.dxf",
        "AC1032\0\0\0\0"                                                  => "image/vnd.dwg",
        "\0\0\0\x1C\0\0\0\x01#{"\0" * 12}GPAT"                            => "image/x-gimp-pat",
        "\0\0\0\x1C\0\0\0\x02#{"\0" * 12}GIMP"                            => "image/x-gimp-gbr",
      })
    end

    it "tells BMP by the size of its info header" do
      it_tells({
        "BM\x36\0\x0C\0\0\0\0\0\x36\0\0\0\x28\0\0\0" => "image/bmp",
        "BM\x1A\0\0\0\0\0\0\0\x1A\0\0\0\x0C\0\0\0"   => "image/bmp",
        "BM\x36\0\x0C\0\0\0\0\0\x36\0\0\0\x63\0\0\0" => nil,
        "BM"                                         => nil,
      })
    end

    it "tells the mime type of the camera raw formats by the leading bytes" do
      it_tells({
        "II*\0\x10\0\0\0CR\x02\0" => "image/x-canon-cr2",
        "II\x1A\0\0\0HEAPCCDR"    => "image/x-canon-crw",
        "IIRO\x08\0\0\0"          => "image/x-olympus-orf",
        "IIRS\x08\0\0\0"          => "image/x-olympus-orf",
        "MMOR\0\0\0\x08"          => "image/x-olympus-orf",
        "IIU\0\x18\0\0\0"         => "image/x-panasonic-rw2",
        "FUJIFILMCCD-RAW 0201"    => "image/x-fuji-raf",
        "\0MRM\0\0\x01\x00"       => "image/x-minolta-mrw",
        "FOVb\0\0\x02\0"          => "image/x-x3f",
        # The TIFF-based ones other than CR2 (i.e. NEF) are told as TIFF, when
        # cut short of their tags
        "II*\0\x08\0\0\0" => "image/tiff",
      })
    end

    it "tells the TIFF-based camera raws by the tags" do
      big_endian = IO::ByteFormat::BigEndian
      nef = Samples.tiff({254 => 1}, "NIKON CORPORATION")
      it_tells({
        nef => "image/x-nikon-nef",
        Samples.tiff({254 => 1}, "NIKON CORPORATION", big_endian) => "image/x-nikon-nef",
        Samples.tiff({254 => 1}, "SONY") => "image/x-sony-arw",
        Samples.tiff({254 => 0, 50706 => 0x0401}, "Leica") => "image/x-adobe-dng",
        # Converted from NEF
        Samples.tiff({254 => 1, 50706 => 0x0401}, "NIKON", big_endian) => "image/x-adobe-dng",
        # Exported from NEF, and of another maker
        Samples.tiff({254 => 0}, "NIKON CORPORATION") => "image/tiff",
        Samples.tiff({254 => 1}, "PENTAX") => "image/tiff",
        # Cut short of the maker, and within the directory
        nef[0, 38] => "image/tiff",
        nef[0, 24] => "image/tiff",
        "II*\0\xFF\xFF\xFF\xFF\0\0" => "image/tiff",
      })
    end

    it "tells the Office Open XML documents by the content type of the main part" do
      ooxml = "application/vnd.openxmlformats-officedocument"
      {
        "#{ooxml}.wordprocessingml.document.main+xml"                      => "#{ooxml}.wordprocessingml.document",
        "#{ooxml}.wordprocessingml.template.main+xml"                      => "#{ooxml}.wordprocessingml.template",
        "#{ooxml}.spreadsheetml.template.main+xml"                         => "#{ooxml}.spreadsheetml.template",
        "#{ooxml}.presentationml.template.main+xml"                        => "#{ooxml}.presentationml.template",
        "#{ooxml}.presentationml.slideshow.main+xml"                       => "#{ooxml}.presentationml.slideshow",
        "application/vnd.ms-word.document.macroEnabled.main+xml"           => "application/vnd.ms-word.document.macroEnabled.12",
        "application/vnd.ms-word.template.macroEnabledTemplate.main+xml"   => "application/vnd.ms-word.template.macroEnabled.12",
        "application/vnd.ms-excel.sheet.macroEnabled.main+xml"             => "application/vnd.ms-excel.sheet.macroEnabled.12",
        "application/vnd.ms-excel.template.macroEnabled.main+xml"          => "application/vnd.ms-excel.template.macroEnabled.12",
        "application/vnd.ms-excel.sheet.binary.macroEnabled.main"          => "application/vnd.ms-excel.sheet.binary.macroEnabled.12",
        "application/vnd.ms-powerpoint.presentation.macroEnabled.main+xml" => "application/vnd.ms-powerpoint.presentation.macroEnabled.12",
        "application/vnd.ms-powerpoint.template.macroEnabled.main+xml"     => "application/vnd.ms-powerpoint.template.macroEnabled.12",
        "application/vnd.ms-powerpoint.slideshow.macroEnabled.main+xml"    => "application/vnd.ms-powerpoint.slideshow.macroEnabled.12",
        "application/vnd.ms-visio.template.main+xml"                       => "application/vnd.ms-visio.template.main+xml",
        "application/vnd.ms-package.3dmanufacturing-3dmodel+xml"           => "model/3mf",
      }.each do |content_type, type|
        xml = Samples.content_types(content_type)
        it_tells({
          Samples.zip_entry("[Content_Types].xml", xml)          => type,
          Samples.deflated_zip_entry("[Content_Types].xml", xml) => type,
        })
      end

      # Of the single quotes, the whitespace around, and another case
      docm = "application/vnd.ms-word.document.macroEnabled"
      it_tells({
        Samples.zip_entry("[Content_Types].xml", "<Override ContentType='#{docm}.main+xml'/>")           => "#{docm}.12",
        Samples.zip_entry("[Content_Types].xml", %(<Override ContentType = "#{docm}.main+xml"/>))        => "#{docm}.12",
        Samples.zip_entry("[Content_Types].xml", %(<Override ContentType="#{docm.downcase}.main+xml"/>)) => "#{docm}.12",
        # Cut short within the attribute
        Samples.zip_entry("[Content_Types].xml", "<Override ContentType") + Samples.zip_entry("word/a.xml")   => "#{ooxml}.wordprocessingml.document",
        Samples.zip_entry("[Content_Types].xml", "<Override ContentType= ") + Samples.zip_entry("word/a.xml") => "#{ooxml}.wordprocessingml.document",
      })

      # The leading content types looked into only, rather than all of them
      it_tells({
        Samples.zip_entry("[Content_Types].xml") +
        Samples.zip_entry("[Content_Types].xml", Samples.content_types("#{docm}.main+xml")) +
        Samples.zip_entry("word/a.xml") => "#{ooxml}.wordprocessingml.document",
      })

      # The (malformed) content types not telling, the directory does
      it_tells({
        Samples.deflated_zip_entry("[Content_Types].xml", "").tap(&.[]=(-1, 0xFF)) + Samples.zip_entry("word/a.xml").to_slice => "#{ooxml}.wordprocessingml.document",
        Samples.zip_entry("[Content_Types].xml", %(<Types ContentType="a)) + Samples.zip_entry("xl/a.xml")                    => "#{ooxml}.spreadsheetml.sheet",
      })

      # Cut short within the deflated data, past the main part
      random = Random.new(42)
      xml = Samples.content_types("application/vnd.ms-word.document.macroEnabled.main+xml") + random.hex(8192)
      docm = Samples.deflated_zip_entry("[Content_Types].xml", xml)
      MimeMagic.from_data?(docm[0, 4096]).should eq "application/vnd.ms-word.document.macroEnabled.12"
    end

    it "tells the iWork documents by the root object" do
      pages = "\0\x2F\x43\0\x8D\x9D\x02\x28\x0A\x08\x01\x12\x06\x08\x90\x4E\x12\0\0"
      # The literal of the size told by the byte following its tag
      keynote = "\0\x4E\x1B\0\xD3\x5E\xF0\x0A\x08\x08\x01\x12\x04\x08\x01\x12\0\x12\x03"
      numbers = "\0\x94\x23\0\xD2\x7B\x28\x08\x08\x01\x12\x04\x08\x01\x12\0\x0A\x03"
      it_tells({
        Samples.zip_entry("Index/Document.iwa", pages)                                          => "application/vnd.apple.pages",
        Samples.zip_entry("Index/Document.iwa", keynote)                                        => "application/vnd.apple.keynote",
        Samples.zip_entry("Data/a.jpg", "a") + Samples.zip_entry("Index/Document.iwa", numbers) => "application/vnd.apple.numbers",
        # Cut short, and of another object
        Samples.zip_entry("Index/Document.iwa", numbers)[0, 60]    => "application/zip",
        Samples.zip_entry("Index/Document.iwa", numbers[0, 16])    => "application/zip",
        Samples.zip_entry("Index/Document.iwa", "Hello, World!\n") => "application/zip",
        Samples.zip_entry("Index/Document.iwa")                    => "application/zip",
      })
    end

    it "tells the mime type of the formats named by file-type" do
      shapefile = "\0\0\x27\x0A#{"\0" * 20}\0\0\0\x40\xE8\x03\0\0#{"\0" * 68}"
      mp1_frame = Bytes[0xFF, 0xFF, 0x18, 0xC4] + Bytes.new(44)
      mpeg2_frame = Bytes[0xFF, 0xF7, 0x44, 0xC4] + Bytes.new(124)
      it_tells({
        "FLIFC1\x90\x5B"                                                  => "image/flif",
        "\xFF\xFE\xFF\x0E".to_slice + "SketchUp Model".encode("UTF-16LE") => "application/vnd.sketchup.skp",
        "\0\0\0\x18ftypM4A\0\0\0\0\x003gp5isom"                           => "audio/mp4",
        "Creative Voice File\x1A\x1A\0\x0A\x01"                           => "audio/x-voc",
        mp1_frame + mp1_frame + mp1_frame                                 => "audio/mpeg",
        # ...of the bitrate changing between the frames
        Bytes[0xFF, 0xFF, 0x44, 0] + Bytes.new(124) + Bytes[0xFF, 0xFF, 0x54, 0] + Bytes.new(156) + Bytes[0xFF, 0xFF, 0x44, 0] => "audio/mpeg",
        # ...the last one being of the invalid bitrate
        Bytes[0xFF, 0xFF, 0x44, 0] + Bytes.new(124) + Bytes[0xFF, 0xFF, 0x54, 0] + Bytes.new(156) + Bytes[0xFF, 0xFF, 0xF4, 0] => nil,
        # ...of MPEG-2 (64 kbps at 24 kHz), and of MPEG-1 (384 kbps at 44.1 kHz),
        # the leading frame being padded
        mpeg2_frame + mpeg2_frame + mpeg2_frame                                                                                => "audio/mpeg",
        Bytes[0xFF, 0xFF, 0xC2, 0] + Bytes.new(416) + Bytes[0xFF, 0xFF, 0xC0, 0] + Bytes.new(412) + Bytes[0xFF, 0xFF, 0xC2, 0] => "audio/mpeg",
        "\x06\x06\xED\xF5\xD8\x1D\x46\xE5\xBD\x31\xEF\xE7\xFE\x74\xB7\x1DDOCUMENT"                                             => "application/x-indesign",
        "!BDN\xA1\x5D\x31\x30SM\x17\0"                                                                                         => "application/vnd.ms-outlook",
        "REGEDIT4\r\n\r\n[HKEY_CURRENT_USER]"                                                                                  => "text/x-ms-regedit",
        "Windows Registry Editor Version 5.00\r\n"                                                                             => "text/x-ms-regedit",
        "\xFF\xFE".to_slice + "Windows Registry Editor Version 5.00\r\n".encode("UTF-16LE")                                    => "text/x-ms-regedit",
        "regf\x01\0\0\0\x01#{"\0" * 11}\x01\0\0\0"                                                                             => "application/x-ms-registry-hive",
        "$FL2@(#) SPSS DATA FILE"                                                                                              => "application/x-spss-sav",
        "$FL3@(#) SPSS DATA FILE"                                                                                              => "application/x-spss-sav",
        "\xFF\xFF\0\0\x07\0\0\0\x04\0\0\0\x01\0\x01\0"                                                                         => "application/x-jmp-data",
        "\0\0\xFF\xFF\0\0\0\x07\0\0\0\x04\0\x01\0\x01"                                                                         => "application/x-jmp-data",
        "Kaydara FBX Binary  \0\x1A\0"                                                                                         => "application/x-fbx",
        "DRACO\x02\x02\x01"                                                                                                    => "application/x-draco",
        "solid SQUARE\n  facet normal 0.0 0.0 1.0\n"                                                                           => "model/stl",
        "solid\nendsolid\n"                                                                                                    => "model/stl",
        "solid x\nendsolid x\n"                                                                                                => "model/stl",
        "PARE\x2C\0\0\0"                                                                                                       => "application/vnd.apache.parquet",
        "~\x10\x04\xFE0MIE\0\0\0\0"                                                                                            => "application/x-mie",
        "~\x18\x04\xFE0MIE\0\0\0\0"                                                                                            => "application/x-mie",
        "book\0\0\0\0mark\0\0\0\0"                                                                                             => "application/x-apple-alias",
        "\x04\0\0\0\x18\0\0\0\x14\0\0\0\x0C\0\0\0{\"files\":{}}"                                                               => "application/x-asar",
        "\0asm\x0D\0\x01\0"                                                                                                    => "application/wasm",
        Samples.zip_entry("META-INF/mozilla.rsa")                                                                              => "application/x-xpinstall",
        "#{shapefile}\0\0\0\x01"                                                                                               => "application/vnd.shp",
        "#{shapefile}\0\0\0\x32"                                                                                               => "application/vnd.shx",
        # Of the records numbered from 0
        "#{shapefile}\0\0\0\0"              => "application/vnd.shp",
        "solid x\n\tfacet  normal 0 0 1\n"  => "model/stl",
        "\0\0\0\x18ftypM4V\0\0\0\0\x003gp5" => "video/mp4",
        # Cut short of the first record
        shapefile => nil,
        # The text, and the binary data alike
        "FLIF is an image format"                      => nil,
        "DRACO is a library"                           => nil,
        "solid state\nof matter\n"                     => nil,
        "solid state\nfacetnormal is not a facet\n"    => nil,
        "solid state\nfacet normality\n"               => nil,
        "solid state\nendsolidify\n"                   => nil,
        "PARENT directory"                             => nil,
        "PARE\bEN\bNT\bT DIRECTORY\n"                  => nil,
        "regfile = open(path, mode)  # the registry\n" => nil,
        "REGEDIT4 is a header\n"                       => nil,
        "!BDN and so on"                               => nil,
        mp1_frame + mp1_frame                          => nil,
        Bytes.new(256, 0xFF_u8)                        => nil,
      })
    end

    it "tells the mime type of the Netpbm formats by the leading bytes" do
      it_tells({
        "P1\n2 2\n"                 => "image/x-portable-bitmap",
        "P2\n2 2\n255\n"            => "image/x-portable-graymap",
        "P3 2 2 255 "               => "image/x-portable-pixmap",
        "P4\n# GIMP\n2 2\n"         => "image/x-portable-bitmap",
        "P5\r\n2 2\r\n255\r\n"      => "image/x-portable-graymap",
        "P6\t2\t2\t255\n"           => "image/x-portable-pixmap",
        "P6\n2 2\n255\n"            => "image/x-portable-pixmap",
        "P7\nWIDTH 2\n"             => "image/x-portable-arbitrarymap",
        "P7\n# comment\nHEIGHT 2\n" => "image/x-portable-arbitrarymap",
        # ...unlike the text, or the headers cut short before the width
        "P1 plan\n"             => nil,
        "P6 is a part number\n" => nil,
        "P7\nwidth 2\n"         => nil,
        "P7\nThis is text\n"    => nil,
        "P7\nWIDTHS 2\n"        => nil,
        "P7\nENDHDR\n"          => "image/x-portable-arbitrarymap",
        "P7\n\nTUPLTYPE RGB\n"  => "image/x-portable-arbitrarymap",
        "P6\n"                  => nil,
      })
    end

    it "tells PNG and APNG apart by the leading chunks" do
      png = "\x89PNG\r\n\x1A\n"
      ihdr = "\0\0\0\x0DIHDR\0\0\0\x10\0\0\0\x10\x08\x06\0\0\0\x1F\xF3\xFF\x61"
      srgb = "\0\0\0\x01sRGB\0\xAE\xCE\x1C\xE9"
      actl = "\0\0\0\x08acTL\0\0\0\x02\0\0\0\0\x0F\x0F\x0F\x0F"
      idat = "\0\0\0\x10IDAT"
      it_tells({
        "#{png}#{ihdr}#{actl}"        => "image/apng",
        "#{png}#{ihdr}#{srgb}#{actl}" => "image/apng",
        "#{png}#{ihdr}#{idat}#{actl}" => "image/png",
        "#{png}#{ihdr}"               => "image/png",
        png                           => "image/png",
        # The chunk told longer than the data
        "#{png}\xFF\xFF\xFF\xFFIHDR" => "image/png",
      })
    end

    it "tells the mime type of the ISO base media formats by the brands" do
      it_tells({
        "\0\0\0\x18ftypmp42\0\0\0\0"         => "video/mp4",
        "\0\0\0\x20ftypisom\0\0\x02\0"       => "video/mp4",
        "\0\0\0\x18ftypiso8\0\0\0\0"         => "video/mp4",
        "\0\0\0\x18ftypmmp4\0\0\0\0"         => "video/mp4",
        "\0\0\0\x18ftypisml\0\0\0\0"         => "video/mp4",
        "\0\0\0\x18ftypNDSC\0\0\0\0"         => "video/mp4",
        "\0\0\0\x18ftypXAVC\0\0\0\0"         => "video/mp4",
        "\0\0\0\x18ftypcaqv\0\0\0\0"         => "video/mp4",
        "\0\0\0\x18stypmsdh\0\0\0\0msdhmsix" => "video/mp4",
        "\0\0\x01\0ftypisom\0\0\0\0"         => "video/mp4",
        "\0\0\0\x20ftypM4A \0\0\0\0"         => "audio/mp4",
        "\0\0\0\x18ftypM4B \0\0\0\0"         => "audio/mp4",
        "\0\0\0\x18ftypF4A \0\0\0\0"         => "audio/mp4",
        "\0\0\0\x18ftypNDAS\0\0\0\0"         => "audio/mp4",
        "\0\0\0\x18ftyp3gp5\0\0\0\0"         => "video/3gpp",
        "\0\0\0\x18ftyp3gr6\0\0\0\0"         => "video/3gpp",
        "\0\0\0\x18ftyp3g2a\0\0\0\0"         => "video/3gpp2",
        "\0\0\0\x18ftypKDDI\0\0\0\0"         => "video/3gpp2",
        "\0\0\0\x14ftypqt  \0\0\x02\0"       => "video/quicktime",
        "\0\0\0\x14ftypmqt \0\0\x02\0"       => "video/quicktime",
        "\0\0\0\x18ftypdby1\0\0\0\0"         => "video/vnd.dvb.file",
        "\0\0\0\x18ftypheic\0\0\0\0"         => "image/heic",
        "\0\0\0\x18ftyphevc\0\0\0\0"         => "image/heic-sequence",
        "\0\0\0\x18ftypmif1\0\0\0\0"         => "image/heif",
        "\0\0\0\x18ftypmsf1\0\0\0\0"         => "image/heif-sequence",
        "\0\0\0\x18ftypavcs\0\0\0\0"         => "image/avcs",
        "\0\0\0\x18ftypavci\0\0\0\0avcimiaf" => "image/avci",
        "\0\0\0\x1Cftypavif\0\0\0\0"         => "image/avif",
        "\0\0\0\x20ftypavis\0\0\0\0"         => "image/avif",
        "\0\0\0\x18ftypcrx \0\0\0\x01"       => "image/x-canon-cr3",
        # Of another brand, or not leading with a short box
        "\0\0\0\x18ftypjp2 " => nil,
        "\0\0\0\x18ftypmp4"  => nil,
        "abcdftypisom"       => nil,
      })
    end

    it "tells the mime type of the HEIF formats by the compatible brands" do
      it_tells({
        "\0\0\0\x1Cftypmif1\0\0\0\0mif1avif" => "image/avif",
        "\0\0\0\x1Cftypmif1\0\0\0\0mif1heic" => "image/heic",
        "\0\0\0\x1Cftypmsf1\0\0\0\0msf1hevc" => "image/heic-sequence",
        "\0\0\0\x1Cftypmiaf\0\0\0\0miafavif" => "image/avif",
        # Past the end of the `ftyp` box, being of the next box
        "\0\0\0\x14ftypmif1\0\0\0\0mif1avif" => "image/heif",
        "\0\0\0\x1Cftypmif1\0\0\0\0mif1miaf" => "image/heif",
      })
    end

    it "tells the fragmented MPEG-4 segments lacking the styp box" do
      moof = "\0\0\x01\0moof\0\0\0\x10mfhd\0\0\0\0\0\0\0\x01\0\0\0\x40traf"
      sidx = "\0\0\0\x2Csidx\x01\0\0\0#{"\0" * 32}"
      it_tells({
        moof                                          => "video/mp4",
        "#{sidx}#{moof}"                              => "video/mp4",
        "#{sidx}\0\0\0\x20emsg\0\0\0\0"               => "video/mp4",
        "\0\0\0\x20prft\0\0\0\x18#{"\0" * 20}#{moof}" => "video/mp4",
        # The leading box cut short (being short itself)
        "\0\0\x20\0sidx\0\0\0\0" => "video/mp4",
        # Not followed by a box of the segment, of another version, longer
        # than 3 bytes tell (i.e. the text), or lacking the `mfhd` box
        "#{sidx}\0\0\0\x10abcd\0\0\0\0"        => nil,
        "\0\0\0\x2Csidx\x02\0\0\0#{"\0" * 32}" => nil,
        "abcdsidx\0\0\0\0 text"                => nil,
        "\0\0\0\x18moof\0\0\0\x10traf\0\0\0\0" => nil,
      })
    end

    it "tells the ISO base media formats of unknown brands by the compatible ones" do
      it_tells({
        "\0\0\0\x20ftypf4v \0\0\x02\0f4v isomiso2avc1" => "video/mp4",
        "\0\0\0\x18ftypzzzz\0\0\0\0zzzzisom"           => "video/mp4",
        "\0\0\0\x18ftypzzzz\0\0\0\0zzzzM4A "           => "audio/mp4",
        "\0\0\0\x1Cftypzzzz\0\0\0\0mif1avif"           => "image/avif",
        "\0\0\0\x18ftypzzzz\0\0\0\0zzzzyyyy"           => nil,
        # Past the end of the `ftyp` box, being of the next box
        "\0\0\0\x14ftypzzzz\0\0\0\0zzzzisom" => nil,
        # Rather than the elementary streams, its size matching their start
        # codes (i.e. of H.264 and MPEG-1 video), or cut short before the brand
        "\0\0\0\x01ftypzzzz\0\0\0\0\0\0\0\x20" => nil,
        "\0\0\x01\xB3ftypzzzz\0\0\0\0zzzz"     => nil,
        "\0\0\0\x01ftyp"                       => nil,
      })
    end

    it "tells the legacy QuickTime videos by the leading atom" do
      it_tells({
        "\0\0\0\x08wide\0\0\0\0mdat"     => "video/quicktime",
        "\0\0\x01\0moov\0\0\0\x6Cmvhd"   => "video/quicktime",
        "\x01\x23\x45\x67mdat\x00\x01"   => "video/quicktime",
        "\0\0\0\x10wide\0\0\0\0mdat"     => nil,
        "src/mdat.c\0\0\0\0\0\0\0\0\0\0" => nil,
      })
    end

    it "tells the mime type of the JPEG 2000 family by the brand" do
      signature = "\0\0\0\x0CjP  \r\n\x87\n"
      it_tells({
        "#{signature}\0\0\0\x14ftypjp2 \0\0\0\0"     => "image/jp2",
        "#{signature}\0\0\0\x14ftypjpx \0\0\0\0"     => "image/jpx",
        "#{signature}\0\0\0\x14ftypjpm \0\0\0\0"     => "image/jpm",
        "#{signature}\0\0\0\x14ftypmjp2\0\0\0\0"     => "video/mj2",
        "\0\0\0\x0CjP2 \r\n\x87\n\0\0\0\x14ftypjp2 " => "image/jp2",
        # Of another brand, and cut short before it
        "#{signature}\0\0\0\x14ftypzzzz\0\0\0\0" => "image/jp2",
        "#{signature}\0\0\0\x14ftyp"             => "image/jp2",
        signature                                => "image/jp2",
      })
    end

    it "tells the mime type of the videos by the leading bytes" do
      it_tells({
        "RIFF\x24\0\0\0AVI LIST"                                                                              => "video/vnd.avi",
        "RIFF\x24\0\0\0CDXAfmt "                                                                              => "video/mpeg",
        Bytes[0x06, 0x0E, 0x2B, 0x34, 0x02, 0x05, 0x01, 0x01, 0x0D, 0x01, 0x02, 0x01, 0x01, 0x02, 0x04, 0x00] => "application/mxf",
        Bytes[0x00, 0x00, 0x01, 0xBA, 0x44]                                                                   => "video/mpeg",
        Bytes[0x00, 0x00, 0x01, 0xB3, 0x16]                                                                   => "video/mpeg",
        Bytes[0, 0, 1, 0xB0, 0x01, 0, 0, 1, 0xB5]                                                             => "video/mp4v-es",
        Bytes[0, 0, 1, 0, 0, 0, 1, 0x20, 0x08, 0xC8]                                                          => "video/mp4v-es",
        Bytes[0, 0, 1, 0x0F, 0xCA, 0x86]                                                                      => "video/vc1",
        Bytes[0x1F, 0x07, 0x00, 0x3F, 0xF8, 0x78, 0x78, 0x78]                                                 => "video/dv",
        "FLV\x01\x05\0\0\0\x09"                                                                               => "video/x-flv",
        Bytes[0x30, 0x26, 0xB2, 0x75, 0x8E, 0x66, 0xCF, 0x11, 0xA6, 0xD9, 0x00, 0xAA, 0x00, 0x62, 0xCE, 0x6C] => "application/vnd.ms-asf",
        "DKIF\0\0\x20\0VP90"                                                                                  => "video/x-ivf",
        Bytes[0x8A, 0x4D, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]                                                 => "video/x-mng",
        ".RMF\0\0\0\x12"                                                                                      => "application/vnd.rn-realmedia",
        "FWS\x0A"                                                                                             => "application/vnd.adobe.flash.movie",
        "CWS\x0A"                                                                                             => "application/vnd.adobe.flash.movie",
      })
    end

    it "tells the H.264 and H.265 streams by the leading NAL unit" do
      it_tells({
        Bytes[0, 0, 0, 1, 0x67, 0x64, 0x00, 0x1F]             => "video/h264",
        Bytes[0, 0, 0, 1, 0x09, 0xF0, 0, 0, 0, 1, 0x67]       => "video/h264",
        Bytes[0, 0, 1, 0x67, 0x42, 0xC0, 0x1E]                => "video/h264",
        Bytes[0, 0, 0, 1, 0x40, 0x01, 0x0C, 0x01]             => "video/h265",
        Bytes[0, 0, 0, 1, 0x46, 0x01, 0x10, 0, 0, 0, 1, 0x40] => "video/h265",
        Bytes[0, 0, 0, 1, 0x65, 0x88]                         => nil,
        Bytes[0, 0, 0, 1, 0xE7]                               => nil,
        Bytes[0, 0, 1]                                        => nil,
        Bytes[0, 0, 0, 1, 0x40, 0x02]                         => nil,
      })
    end

    it "tells the MPEG transport streams by the sync bytes of the packets" do
      it_tells({
        Samples.ts_packets(188, 3)                       => "video/mp2t",
        Samples.ts_packets(192, 5)                       => "video/mp2t",
        Samples.ts_packets(188, 3).tap(&.swap(376, 377)) => nil,
        Samples.ts_packets(188, 2)                       => nil,
        # The adaptation field control being the reserved one (`0b00`)
        Samples.with_bytes_at(188 * 3, 0x47, {0, 188, 376}) => nil,
      })
    end

    it "tells the mime type of the Matroska formats by the EBML header" do
      ebml_header = "\x42\x86\x81\x01\x42\xF7\x81\x01\x42\xF2\x81\x04\x42\xF3\x81\x08"
      it_tells({
        "\x1A\x45\xDF\xA3\x9F#{ebml_header}\x42\x82\x84webm\x42\x87\x81\x04"                     => "video/webm",
        "\x1A\x45\xDF\xA3\x01\0\0\0\0\0\0\x23#{ebml_header}\x42\x82\x88matroska\x42\x87\x81\x04" => "video/matroska",
        # Padded with the NULs, and cut short before the `DocType`
        "\x1A\x45\xDF\xA3\xA1#{ebml_header}\x42\x82\x86webm\0\0" => "video/webm",
        "\x1A\x45\xDF\xA3\x9F\x42\x86\x81"                       => "video/matroska",
        "\x1A\x45\xDF\xA3"                                       => "video/matroska",
        # The `DocType` told longer than the data, and of another format
        "\x1A\x45\xDF\xA3\x87\x42\x82\xFFwebm" => "video/matroska",
        "\x1A\x45\xDF\xA3\x87\x42\x82\x84abcd" => nil,
      })
    end

    it "tells the mime type of the Ogg formats by the first stream" do
      page_header = "OggS\0\x02#{"\0" * 20}\x01\x2A"
      it_tells({
        "#{page_header}\x80theora\x03\x02" => "video/ogg",
        "#{page_header}BBCD\0\0\0\0"       => "video/ogg",
        "#{page_header}fishead\0\x03\0"    => "video/ogg",
        "#{page_header}\x01vorbis\0\0"     => "audio/ogg",
        "#{page_header}OpusHead\x01\x02"   => "audio/ogg",
        "#{page_header}\x7FFLAC\x01\0"     => "audio/ogg",
        "#{page_header}Speex   1.2"        => "audio/ogg",
        "#{page_header}\x80kate\0\0\0"     => "application/ogg",
        "OggS\0\x02\0\0"                   => "application/ogg",
        "OggS\x01\x02\0\0"                 => nil,
      })
    end

    it "tells the mime type of the audio by the leading bytes" do
      it_tells({
        "RIFF\x24\0\0\0WAVEfmt "                        => "audio/wav",
        "RF64\xFF\xFF\xFF\xFFWAVEds64"                  => "audio/wav",
        "BW64\xFF\xFF\xFF\xFFWAVEds64"                  => "audio/wav",
        "RIFF\x24\0\0\0RMIDdata"                        => "audio/midi",
        "RIFF\x24\0\0\0QLCMfmt "                        => "audio/qcelp",
        "FORM\0\0\x10\0AIFFCOMM"                        => "audio/x-aiff",
        "FORM\0\0\x10\0AIFCFVER"                        => "audio/x-aiff",
        "ID3\x04\0\0\0\0\x10\x00"                       => "audio/mpeg",
        Bytes[0xFF, 0xFB, 0x90, 0x64]                   => "audio/mpeg",
        Bytes[0xFF, 0xFA, 0x90, 0x64]                   => "audio/mpeg",
        Bytes[0xFF, 0xFD, 0x90, 0x04]                   => "audio/mpeg",
        Bytes[0xFF, 0xFC, 0x90, 0x04]                   => "audio/mpeg",
        Bytes[0xFF, 0xF5, 0x80, 0x04]                   => "audio/mpeg",
        Bytes[0xFF, 0xF4, 0x80, 0x04]                   => "audio/mpeg",
        Bytes[0xFF, 0xE3, 0x18, 0xC4]                   => "audio/mpeg",
        Bytes[0xFF, 0xF1, 0x50, 0x80]                   => "audio/aac",
        Bytes[0xFF, 0xF9, 0x50, 0x80]                   => "audio/aac",
        Bytes[0xFF, 0xF0, 0x50, 0x80]                   => "audio/aac",
        Bytes[0xFF, 0xF8, 0x50, 0x80]                   => "audio/aac",
        "ADIF\0\0"                                      => "audio/aac",
        Bytes[0x0B, 0x77, 0x3D, 0x9E]                   => "audio/ac3",
        Bytes[0x0B, 0x77, 0x3D, 0x9E, 0x10, 0x40]       => "audio/ac3",
        Bytes[0x0B, 0x77, 0x01, 0xFF, 0x3F, 0x80]       => "audio/eac3",
        Bytes[0x7F, 0xFE, 0x80, 0x01, 0xFC, 0x3C]       => "audio/vnd.dts",
        Bytes[0xFE, 0x7F, 0x01, 0x80, 0x3C, 0xFC]       => "audio/vnd.dts",
        Bytes[0x1F, 0xFF, 0xE8, 0x00, 0x07, 0xF0]       => "audio/vnd.dts",
        Bytes[0xFF, 0x1F, 0x00, 0xE8, 0xF0, 0x07]       => "audio/vnd.dts",
        Bytes[0x64, 0x58, 0x20, 0x25, 0x00, 0x20]       => "audio/vnd.dts.hd",
        "ID3\x04\0\0\0\0\0\x02\0\0fLaC"                 => "audio/flac",
        "ID3\x03\0\x10\0\0\0\x01\0#{"\0" * 10}\xFF\xF1" => "audio/aac",
        "ID3\x04\0\0\0\0\0\x02\0\0\xFF\xFB"             => "audio/mpeg",
        "ID3\x04\0\0\0\0\x7F\x7F"                       => "audio/mpeg",
        "fLaC\0\0\0\x22"                                => "audio/flac",
        "#!AMR\n"                                       => "audio/amr",
        "#!AMR-WB\n"                                    => "audio/amr-wb",
        "caff\0\x01\0\0"                                => "audio/x-caf",
        ".snd\0\0\0\x18"                                => "audio/basic",
        "MThd\0\0\0\x06"                                => "audio/midi",
        "DSD \x1C\0\0\0"                                => "audio/x-dsf",
        "FRM8\0\0\0\0\0\0\x10\0DSD "                    => "audio/x-dff",
        "MAC \x96\x0F"                                  => "audio/x-ape",
        "wvpk\x20\0\0\0"                                => "audio/x-wavpack",
        "TTA1\x01\0"                                    => "audio/x-tta",
        "MPCKSH"                                        => "audio/x-musepack",
        "MP+\x17"                                       => "audio/x-musepack",
        # The invalid ID3v2 tags (of another version, or the size not being
        # syncsafe), and the AC-3 sync of an invalid `bsid`
        "ID3\x05\0\0\0\0\x10\x00"        => nil,
        "ID3\x03\0\0\x80\0\x10\x00"      => nil,
        "ID3\x04\0"                      => nil,
        Bytes[0x0B, 0x77, 0, 0, 0, 0xF8] => nil,
      })
    end

    it "tells the mime type of the archives and compressed data" do
      it_tells({
        Bytes[0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C, 0, 4]           => "application/x-7z-compressed",
        Bytes[0x1F, 0x8B, 0x08, 0, 0, 0, 0, 0]                    => "application/gzip",
        "BZh91AY&SY"                                              => "application/x-bzip2",
        Bytes[0xFD, 0x37, 0x7A, 0x58, 0x5A, 0x00, 0x00, 0x04]     => "application/x-xz",
        "LZIP\x01\x0C"                                            => "application/x-lzip",
        Bytes[0x1F, 0x9D, 0x90]                                   => "application/x-compress",
        "Rar!\x1A\x07\0\xCF"                                      => "application/vnd.rar",
        "Rar!\x1A\x07\x01\0"                                      => "application/vnd.rar",
        "xar!\0\x1C"                                              => "application/x-xar",
        "!<arch>\ndebian-binary   1342943816  0     0     100644" => "application/vnd.debian.binary-package",
        "!<arch>\nfoo.o/          "                               => "application/x-archive",
        Bytes[0xED, 0xAB, 0xEE, 0xDB, 0x03, 0x00]                 => "application/x-rpm",
        "drpm"                                                    => "application/x-rpm",
        "MSCF\0\0\0\0\x10\x20"                                    => "application/vnd.ms-cab-compressed",
        "ISc(\x01\0\0\x04"                                        => "application/x-installshield",
        "070701000A0B0C"                                          => "application/x-cpio",
        Samples.binary_cpio_header("hello.txt")                   => "application/x-cpio",
        "Cr24\x03\0\0\0"                                          => "application/x-chrome-extension",
        "PAR2\0PKT"                                               => "application/x-par2",
        "WARC/1.0\r\n"                                            => "application/warc",
        "QFI\xFB\0\0\0\x03"                                       => "application/x-qemu-disk",
        Bytes[0x28, 0xB5, 0x2F, 0xFD, 0x04, 0x00]                 => "application/zstd",
        # Skippable frames (followed by a Zstandard one, or cut short)
        Bytes[0x50, 0x2A, 0x4D, 0x18, 4, 0, 0, 0, 1, 2, 3, 4, 0x28, 0xB5, 0x2F, 0xFD]                   => "application/zstd",
        Bytes[0x50, 0x2A, 0x4D, 0x18, 4, 0, 0, 0, 1, 2, 3, 4, 0x04, 0x22, 0x4D, 0x18, 0x64, 0x40, 0xA7] => "application/x-lz4",
        # ...telling neither, being shared by both, when only they are found
        Bytes[0x5F, 0x2A, 0x4D, 0x18, 0xFF, 0, 0, 0, 1, 2]    => nil,
        Bytes[0x50, 0x2A, 0x4D, 0x18, 4, 0, 0, 0, 1, 2, 3, 4] => nil,
        Bytes[0x04, 0x22, 0x4D, 0x18, 0x64, 0x40, 0xA7]       => "application/x-lz4",
        Bytes[0x02, 0x21, 0x4C, 0x18]                         => "application/x-lz4",
        # The LZ4 frame descriptor of another version
        Bytes[0x04, 0x22, 0x4D, 0x18, 0x00, 0x40] => nil,
      })
    end

    it "tells the tar archives by the magic, or the checksum of the header" do
      it_tells({
        Samples.tar_header("hello.txt")                                                          => "application/x-tar",
        Samples.tar_header("hello.txt", ustar: false)                                            => "application/x-tar",
        Samples.tar_header("hello.txt", ustar: false)[0, 511]                                    => nil,
        Samples.tar_header("hello.txt", ustar: false).tap { |header| header[0] = 'j'.ord.to_u8 } => nil,
      })
    end

    it "tells the tar archives by the checksum, padded on either side" do
      header = Samples.tar_header("hello.txt", ustar: false)
      digits = String.new(header[148, 6])
      {
        " #{digits}\0"                      => "application/x-tar",
        "\0#{digits} "                      => "application/x-tar",
        "#{digits[0, 3]} #{digits[3, 3]}\0" => nil,
        "#{digits}x\0"                      => nil,
      }.each do |field, type|
        field.to_slice.copy_to(header + 148)
        MimeMagic.from_data?(header).should eq type
      end
    end

    it "tells the ZIP-based formats by their entries" do
      # An APK stored (whole) in an entry of a plain archive
      inner_apk = Samples.zip_entry("AndroidManifest.xml")
      it_tells({
        Samples.zip_entry("mimetype", "application/vnd.oasis.opendocument.text") + Samples.zip_entry("content.xml") => "application/vnd.oasis.opendocument.text",
        Samples.zip_entry("mimetype", "application/vnd.oasis.opendocument.spreadsheet")                             => "application/vnd.oasis.opendocument.spreadsheet",
        Samples.zip_entry("mimetype", "application/epub+zip")                                                       => "application/epub+zip",
        Samples.zip_entry("mimetype", "application/epub+zip\n")                                                     => "application/epub+zip",
        # Longer than any mime type (and a line terminator following it)
        Samples.zip_entry("mimetype", "application/epub+zip#{" " * 256}")                                                                => "application/zip",
        Samples.zip_entry("mimetype", "image/openraster\n")                                                                              => "image/openraster",
        Samples.zip_entry("mimetype", "not a mime type")                                                                                 => "application/zip",
        Samples.zip_entry("[Content_Types].xml", "<Types/>") + Samples.zip_entry("_rels/.rels") + Samples.zip_entry("word/document.xml") => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        Samples.zip_entry("[Content_Types].xml") + Samples.zip_entry("xl/workbook.xml")                                                  => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        Samples.zip_entry("_rels/.rels") + Samples.zip_entry("ppt/presentation.xml")                                                     => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        Samples.zip_entry("[Content_Types].xml") + Samples.zip_entry("visio/document.xml")                                               => "application/vnd.ms-visio.drawing.main+xml",
        Samples.zip_entry("word/document.xml")                                                                                           => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        # The entry size told by the data descriptor, following the content
        Samples.zip_entry("[Content_Types].xml", "<Types/>", flags: 8, compressed_size: 0) + Samples.zip_data_descriptor(8) + Samples.zip_entry("word/document.xml")                   => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        Samples.zip_entry("[Content_Types].xml", "<Types/>", flags: 8, compressed_size: 0) + Samples.zip_data_descriptor(8, signature: false) + Samples.zip_entry("word/document.xml") => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        Samples.zip_entry("[Content_Types].xml", "<Types/>", flags: 8, compressed_size: 0) + Samples.zip_data_descriptor(8, zip64: true) + Samples.zip_entry("word/document.xml")      => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        # ...unlike the local file headers within the content (i.e. of an
        # archive stored in it), not preceded by the descriptor
        Samples.zip_entry("notes.zip", inner_apk, flags: 8, compressed_size: 0) + Samples.zip_data_descriptor(inner_apk.bytesize) + Samples.zip_entry("notes.txt") => "application/zip",
        Samples.zip_entry("META-INF/MANIFEST.MF") + Samples.zip_entry("AndroidManifest.xml")                                                                       => "application/vnd.android.package-archive",
        Samples.zip_entry("META-INF/") + Samples.zip_entry("META-INF/MANIFEST.MF")                                                                                 => "application/java-archive",
        Samples.zip_entry("META-INF/", extra: "\xFE\xCA\0\0")                                                                                                      => "application/java-archive",
        # The executable JAR marker not telling apart the later APK entries
        Samples.zip_entry("META-INF/", extra: "\xFE\xCA\0\0") + Samples.zip_entry("AndroidManifest.xml") => "application/vnd.android.package-archive",
        Samples.zip_entry("doc.kml")                                                                     => "application/vnd.google-earth.kmz",
        # Not leading with the entries of the formats, or of other ones
        Samples.zip_entry("notes.txt") + Samples.zip_entry("word/document.xml") => "application/zip",
        Samples.zip_entry("a.txt", "Hello")                                     => "application/zip",
        "PK00#{Samples.zip_entry("a.txt")}"                                     => "application/zip",
        "PK\x05\x06#{"\0" * 18}"                                                => "application/zip",
      })
    end

    it "tells the OLE compound files by their root storage, or the streams" do
      word = Bytes[0x06, 0x09, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46]
      msi = Bytes[0x84, 0x10, 0x0C, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46]
      publisher = Bytes[0x01, 0x12, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46]
      it_tells({
        Samples.ole_file(word)                                                                           => "application/msword",
        Samples.ole_file(msi)                                                                            => "application/x-msi",
        Samples.ole_file(publisher)                                                                      => "application/vnd.ms-publisher",
        Samples.ole_file(streams: ["\x05SummaryInformation", "Workbook"])                                => "application/vnd.ms-excel",
        Samples.ole_file(streams: ["PowerPoint Document"])                                               => "application/vnd.ms-powerpoint",
        Samples.ole_file(streams: ["__properties_version1.0"])                                           => "application/vnd.ms-outlook",
        Samples.ole_file(sector: 7, first_sector: Bytes[0x09, 0x08, 0x10, 0x00, 0x00, 0x06, 0x05, 0x00]) => "application/vnd.ms-excel",
        Samples.ole_file(sector: 390, first_sector: Bytes[0xEC, 0xA5, 0xC1, 0x00])                       => "application/msword",
        Samples.ole_file(sector: 390, first_sector: Bytes[0xDC, 0xA5, 0x68, 0x00])                       => "application/msword",
        Samples.ole_file(streams: ["Contents"])                                                          => "application/x-ole-storage",
        Samples.ole_file(sector: 0x7FFFFFFF)                                                             => "application/x-ole-storage",
      })
    end

    it "tells the mime type of the documents by the leading bytes" do
      it_tells({
        "%PDF-1.7\n"                                                                                          => "application/pdf",
        "\0\x01junk\n%PDF-1.4\n"                                                                              => "application/pdf",
        "%FDF-1.2\n"                                                                                          => "application/fdf",
        "%!PS-Adobe-3.0 EPSF-3.0\n"                                                                           => "application/postscript",
        Bytes[0xC5, 0xD0, 0xD3, 0xC6, 0x1E, 0x00]                                                             => "application/postscript",
        "{\\rtf1\\ansi\\deff0"                                                                                => "application/rtf",
        "ITOLITLS\x01\0\0\0"                                                                                  => "application/x-ms-reader",
        "ITSF\x03\0\0\0\x60\0\0\0\x01\0\0\0"                                                                  => "application/vnd.ms-htmlhelp",
        "HSP\x01\x9B\0\0\0"                                                                                   => "application/x-os2-inf",
        "HSP\x10\x9B\0\0\0"                                                                                   => "application/x-os2-hlp",
        Bytes[0xE4, 0x52, 0x5C, 0x7B, 0x8C, 0xD8, 0xA7, 0x4D, 0xAE, 0xB1, 0x53, 0x78, 0xD0, 0x29, 0x96, 0xD3] => "application/onenote",
        "\xFFWPC\x10\0\0\0\x01\x0A"                                                                           => "application/vnd.wordperfect",
        "#{"\0" * 60}BOOKMOBI"                                                                                => "application/x-mobipocket-ebook",
        "<MakerFile 5.5Q>\0\0"                                                                                => "application/vnd.framemaker",
        "\0\0\x02\0\x06\x04\x06\0#{"\0" * 14}"                                                                => "application/vnd.lotus-1-2-3",
        "-----BEGIN CERTIFICATE-----\n"                                                                       => "application/pem-certificate-chain",
        "-----BEGIN PKCS7-----\n"                                                                             => "application/pkcs7-signature",
        "-----BEGIN PGP SIGNATURE-----\n"                                                                     => "application/pgp-signature",
        "-----BEGIN PGP PUBLIC KEY BLOCK-----\n"                                                              => "application/pgp-keys",
        "-----BEGIN PGP MESSAGE-----\n"                                                                       => "application/pgp-encrypted",
        "-----BEGIN RSA PUBLIC KEY-----\n"                                                                    => "text/x-ssl-public-key",
        "-----BEGIN EC PRIVATE KEY-----\n"                                                                    => "application/x-pem-file",
        "NES\0\x02\x01"                                                                                       => "application/x-nes-rom",
        "\x80\x01\xE4\x16\0\0%PS-AdobeFont-1.0"                                                               => "font/x-postscript-pfb",
        "-----BEGIN RSA PRIVATE KEY-----\n"                                                                   => "text/x-ssl-private-key",
        # PKCS #7 signed data, and PKCS #12 archive (DER)
        Bytes[0x30, 0x82, 0x05, 0x00, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02, 0xA0]                                     => "application/pkcs7-signature",
        Bytes[0x30, 0x82, 0x0A, 0x00, 0x02, 0x01, 0x03, 0x30, 0x82, 0x09, 0x00, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x01] => "application/pkcs12",
      })
    end

    it "tells the mime type of the data, models and alike" do
      it_tells({
        "SQLite format 3\0#{"\0" * 52}GPKG\0\0" => "application/geopackage+sqlite3",
        "SQLite format 3\0#{"\0" * 52}GP10\0\0" => "application/geopackage+sqlite3",
        "-----BEGIN CERTIFICATE REQUEST-----\n" => "application/x-pem-file",
        "SQLite format 3\0\x10\0"               => "application/vnd.sqlite3",
        "\0\x01\0\0Standard Jet DB\0"           => "application/vnd.ms-access",
        "\0\x01\0\0Standard ACE DB\0"           => "application/vnd.ms-access",
        # The header (65 bytes long, of 1 field) and the records (10 bytes long)
        "\x03\x7C\x0C\x19\0\0\0\0\x41\0\x0A\0#{"\0" * 56}"       => "application/vnd.dbf",
        "\x03\x7C\x0C\x19#{"\0" * 64}"                           => nil,
        "00714cam a2200205 a 4500\x1E"                           => "application/marc",
        "PAR1\x15\x04"                                           => "application/vnd.apache.parquet",
        "ARROW1\0\0\xFF\xFF"                                     => "application/vnd.apache.arrow.file",
        Bytes[0xD9, 0xD9, 0xF7, 0xA1]                            => "application/cbor",
        "d8:announce35:udp://"                                   => "application/x-bittorrent",
        Bytes[0xD4, 0xC3, 0xB2, 0xA1, 0x02, 0x00]                => "application/vnd.tcpdump.pcap",
        "GRIB\0\0\0\x02"                                         => "application/grib",
        "BUFR\0\0\x3C\x04"                                       => "application/bufr",
        "glTF\x02\0\0\0\x20\0\0\0"                               => "model/gltf-binary",
        "#{"\0" * 128}DICM\x02\0"                                => "application/dicom",
        "TZif2#{"\0" * 15}#{"\0\0\0\x01" * 6}"                   => "application/tzif",
        "TZif2#{"\0" * 15}#{"\0\0\0\x01" * 4}\0\0\0\0\0\0\0\x01" => nil,
      })
    end

    it "tells the mime type of the executables and bytecode" do
      # The relocation table (`e_lfarlc`) at 0x40, following the new header's
      # offset (`e_lfanew`), unlike the DOS-only ones, having it at 0x1C
      mz = "MZ#{"\0" * 22}\x40\0#{"\0" * 34}"
      pe = "#{mz}\x80\0\0\0#{"\0" * 64}PE\0\0\x4C\x01"
      dos = "#{mz}\x40\0\0\0\x0E\x1F\xBA\x0E#{"\0" * 4}"
      dos_only = "MZ\x90\0\x03\0\0\0\x04\0\0\0\xFF\xFF\0\0\xB8\0\0\0\0\0\0\0\x1C\0\0\0"
      elf = "\x7FELF\x02\x01\x01#{"\0" * 9}"
      it_tells({
        pe                => "application/vnd.microsoft.portable-executable",
        dos               => "application/x-dosexec",
        "#{mz}\0\x10\0\0" => "application/vnd.microsoft.portable-executable",
        dos_only          => "application/x-dosexec",
        # ...unlike the text, its bytes read as a far larger offset
        "MZ is the ISO country code of Mozambique, used in the addresses there.\n" => nil,
        "#{elf}\x02\0\x3E\0"                                                       => "application/x-executable",
        "#{elf}\x03\0\x3E\0"                                                       => "application/x-sharedlib",
        "#{elf}\x01\0\x3E\0"                                                       => "application/x-object",
        "#{elf}\x04\0\x3E\0"                                                       => "application/x-coredump",
        "\x7FELF\x01\x02\x01#{"\0" * 9}\0\x02\0\x08"                               => "application/x-executable",
        "#{elf}\xFE\xFF"                                                           => "application/x-elf",
        Bytes[0xCF, 0xFA, 0xED, 0xFE, 0x07, 0x00, 0x00, 0x01]                      => "application/x-mach-binary",
        Bytes[0xCA, 0xFE, 0xBA, 0xBE, 0x00, 0x00, 0x00, 0x02]                      => "application/x-mach-binary",
        Bytes[0xCA, 0xFE, 0xBA, 0xBE, 0x00, 0x00, 0x00, 0x34]                      => "application/x-java",
        Bytes[0x00, 0x61, 0x73, 0x6D, 0x01, 0x00, 0x00, 0x00]                      => "application/wasm",
        "BC\xC0\xDE\x35\x14"                                                       => "application/x-llvm",
        Bytes[0x4C, 0x00, 0x00, 0x00, 0x01, 0x14, 0x02, 0x00, 0x00, 0x00]          => "application/x-ms-shortcut",
        "NES\x1A\x02\x01"                                                          => "application/x-nes-rom",
        "dex\n035\0"                                                               => "application/vnd.android.dex",
        "dey\n036\0"                                                               => "application/vnd.android.dey",
        Bytes[0x55, 0x0D, 0x0D, 0x0A, 0x00, 0x00, 0x00, 0x00]                      => "application/x-bytecode.python",
        "dex\nabc\0"                                                               => nil,
        "MZ"                                                                       => nil,
      })
    end

    it "tells the mime type of the disk images, captures, models and bytecode" do
      safetensors_header = %({"__metadata__":{"format":"pt"}})
      it_tells({
        # Disk images (the ISO 9660 ones lying past the leading bytes)
        "KDMV\x01\x00\x00\x00\x03\x00\x00\x00"                                                           => "application/x-vmdk-disk",
        "# Disk DescriptorFile\nversion=1\n"                                                             => "application/x-vmdk-disk",
        "vhdxfile\x00\x00"                                                                               => "application/x-vhdx-disk",
        "<<< Oracle VM VirtualBox Disk Image >>>\n".ljust(64, '\0') + "\x7F\x10\xDA\xBE\x01\x00\x01\x00" => "application/x-vdi-disk",
        "<<< Oracle VM VirtualBox Disk Image >>>\n".ljust(64, '\0') + "\x00\x00\x00\x00"                 => nil,
        "LUKS\xBA\xBE\x00\x01aes\x00"                                                                    => "application/x-raw-disk-image",
        "LUKS\xBA\xBE\x00\x02\x00\x00\x00\x00\x00\x00\x40\x00"                                           => "application/x-raw-disk-image",
        # Compressed data: lzop, lrzip and raw LZMA, streamed (of the unknown
        # size) and not, with the dictionaries of 2^n and 2^n + 2^(n-1) bytes
        "\x89LZO\x00\r\n\x1A\n\x10\x40"                                => "application/x-lzop",
        "LRZI\x00\x06"                                                 => "application/x-lrzip",
        "\x5D\x00\x00\x80\x00#{"\xFF" * 8}\x00\x26"                    => "application/x-lzma",
        "\x5D\x00\x80\x01\x00\x40\x0D\x03\x00\x00\x00\x00\x00\x00\x26" => "application/x-lzma",
        # ...unlike the ones of the other dictionary sizes, or compressed
        # data, or the text
        "\x5D\x00\x50\x01\x00\x40\x0D\x03\x00\x00\x00\x00\x00\x00\x26" => nil,
        "\x5D\x00\x00\x80\x00#{"\xFF" * 8}\x01\x26"                    => nil,
        "\x5D\x00\x00\x80\x00\x40\x0D\x03\x00\x00\x00\x00\xFF\x00\x26" => nil,
        "] not LZMA, but text\n"                                       => nil,
        # Data and models
        "Obj\x01\x04\x16avro.schema"                                                             => "application/x-avro",
        "ORC\x12\x00\x00\x8B\x0A"                                                                => "application/x-orc",
        "ORCHESTRA\nscore\n"                                                                     => nil,
        "GGUF\x03\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00"                                   => "application/x-gguf",
        String.new(Bytes[safetensors_header.bytesize, 0, 0, 0, 0, 0, 0, 0]) + safetensors_header => "application/x-safetensors",
        "\x00\x00\x00\x00\x00\x00\x00\x00{\"\"}"                                                 => nil,
        "\x1C\x00\x00\x00TFL3\x00\x00"                                                           => "application/x-tflite",
        # Captures, logs and dumps: pcapng in either byte order, EVTX, minidumps
        # and ESE databases
        "\n\r\r\n\x1C\x00\x00\x00\x4D\x3C\x2B\x1A\x01\x00\x00\x00" => "application/x-pcapng",
        "\n\r\r\n\x00\x00\x00\x1C\x1A\x2B\x3C\x4D\x00\x01\x00\x00" => "application/x-pcapng",
        "ElfFile\x00\x00\x00"                                      => "application/x-ms-evtx",
        "MDMP\x93\xA7\x00\x00"                                     => "application/x-dmp",
        "\x12\x34\x56\x78\xEF\xCD\xAB\x89\x20\x06\x00\x00"         => "application/x-ms-ese",
        # Bytecode, serialized objects, keystores, modules and catalogs
        "\x1BLuaT\x00"                                     => "application/x-lua-bytecode",
        "FOR1\x00\x00\x02\x10BEAMAtU8"                     => "application/x-erlang-beam",
        "FOR1\x00\x00\x02\x10ABCD"                         => nil,
        "\xAC\xED\x00\x05\x73\x72"                         => "application/x-java-serialized-object",
        "\xFE\xED\xFE\xED\x00\x00\x00\x02\x00\x00\x00\x01" => "application/x-java-keystore",
        "\xCE\xCE\xCE\xCE\x00\x00\x00\x02"                 => "application/x-java-jce-keystore",
        "JM\x01\x00PK\x03\x04"                             => "application/x-java-jmod",
        "\xDE\x12\x04\x95\x00\x00\x00\x00"                 => "application/x-gettext-translation",
        "\x95\x04\x12\xDE\x00\x00\x00\x00"                 => "application/x-gettext-translation",
        # TNEF (i.e. `winmail.dat`) and JPEG-LS, checked before JPEG
        "\x78\x9F\x3E\x22\x01\x00\x01\x06\x90" => "application/vnd.ms-tnef",
        "\xFF\xD8\xFF\xF7\x00\x0B\x08"         => "image/jls",
      })
    end

    it "tells the variants of the formats sharing a mime type" do
      # Spelled out byte by byte (unlike the escaped signatures), so that a
      # mistyped signature isn't mirrored by its sample
      module_header = "Song".to_slice + Bytes.new(1076)
      it_tells({
        "  0\r\nSECTION\r\n  2\r\nHEADER\r\n"                                      => "image/vnd.dxf",
        "0\nSECTION\n2\nHEADER\n"                                                  => "image/vnd.dxf",
        "0\r\nSECTION\r\n2\r\nHEADER\r\n"                                          => "image/vnd.dxf",
        Bytes[0x5A, 0x57, 0x53, 0x0D, 0x10, 0x00, 0x00, 0x00]                      => "application/vnd.adobe.flash.movie",
        Bytes[0xFF, 0xF3, 0x90, 0x64]                                              => "audio/mpeg",
        Bytes[0xFF, 0xF2, 0x90, 0x64]                                              => "audio/mpeg",
        Bytes[0xFF, 0xE2, 0x50, 0x00]                                              => "audio/mpeg",
        "070707000000000000"                                                       => "application/x-cpio",
        "070702000000000000"                                                       => "application/x-cpio",
        Samples.binary_cpio_header("hello.txt", format: IO::ByteFormat::BigEndian) => "application/x-cpio",
        Samples.binary_cpio_header("TRAILER!!!", mode: 0)                          => "application/x-cpio",
        # ...unlike the ones of no file type, or of the name not terminated
        Samples.binary_cpio_header("hello.txt", mode: 0o644)                   => nil,
        Samples.binary_cpio_header("hello.txt").tap { |data| data[-1] = 0x41 } => nil,
        "WARC/1.1\r\nWARC-Type: warcinfo\r\n"                                  => "application/warc",
        Bytes[0x4B, 0x44, 0x4D, 0x56, 0x02, 0x00, 0x00, 0x00]                  => "application/x-vmdk-disk",
        Bytes[0x4B, 0x44, 0x4D, 0x56, 0x03, 0x00, 0x00, 0x00]                  => "application/x-vmdk-disk",
        "%!FontType1-1.0: Example 001.000\n"                                   => "application/x-font-type1",
        "-----BEGIN PGP PRIVATE KEY BLOCK-----\n"                              => "application/pgp-keys",
        Bytes[0x43, 0x44, 0x46, 0x02, 0x00, 0x00, 0x00, 0x00]                  => "application/x-netcdf",
        Bytes[0x47, 0x47, 0x55, 0x46, 0x01, 0x00, 0x00, 0x00]                  => "application/x-gguf",
        Bytes[0x47, 0x47, 0x55, 0x46, 0x02, 0x00, 0x00, 0x00]                  => "application/x-gguf",
        Bytes[0xA1, 0xB2, 0xC3, 0xD4, 0x00, 0x02, 0x00, 0x04]                  => "application/vnd.tcpdump.pcap",
        Bytes[0xA1, 0xB2, 0x3C, 0x4D, 0x00, 0x02, 0x00, 0x04]                  => "application/vnd.tcpdump.pcap",
        Bytes[0x4D, 0x3C, 0xB2, 0xA1, 0x02, 0x00, 0x04, 0x00]                  => "application/vnd.tcpdump.pcap",
        Bytes[0x67, 0x6C, 0x54, 0x46, 0x01, 0x00, 0x00, 0x00]                  => "model/gltf-binary",
        Bytes[0xDE, 0xC0, 0x17, 0x0B, 0x00, 0x00, 0x00, 0x00]                  => "application/x-llvm",
        Bytes[0xFE, 0xED, 0xFE, 0xED, 0x00, 0x00, 0x00, 0x01]                  => "application/x-java-keystore",
        Bytes[0x74, 0x74, 0x63, 0x66, 0x00, 0x02, 0x00, 0x00]                  => "font/collection",
        Bytes[0x80, 0x01, 0xE4, 0x16, 0x00, 0x00] + "%!FontType1-1.0".to_slice => "font/x-postscript-pfb",
        module_header + "M!K!".to_slice                                        => "audio/x-mod",
        module_header + "FLT4".to_slice                                        => "audio/x-mod",
        module_header + "FLT8".to_slice                                        => "audio/x-mod",
        module_header + "4CHN".to_slice                                        => "audio/x-mod",
        module_header + "6CHN".to_slice                                        => "audio/x-mod",
        module_header + "8CHN".to_slice                                        => "audio/x-mod",
      })
    end

    it "tells the mime type of the fonts" do
      # The version (0x00020001) little-endian, as of the real files
      eot = Bytes.new(36).tap do |data|
        Bytes[0x01, 0x00, 0x02, 0x00].copy_to(data + 8)
        "LP".to_slice.copy_to(data + 34)
      end
      eot_v1 = eot.dup.tap { |data| Bytes[0x00, 0x00, 0x01, 0x00].copy_to(data + 8) }
      eot_v22 = eot.dup.tap { |data| Bytes[0x02, 0x00, 0x02, 0x00].copy_to(data + 8) }
      # ...and of the minor version off the spec, as written by some tools
      eot_v2x = eot.dup.tap { |data| Bytes[0x00, 0x10, 0x02, 0x00].copy_to(data + 8) }
      # ...unlike the big-endian ones
      eot_be = eot.dup.tap { |data| Bytes[0x00, 0x02, 0x00, 0x01].copy_to(data + 8) }
      it_tells({
        "\0\x01\0\0\0\x10\x01\0\0\x04\0\x0CGDEF"             => "font/ttf",
        "true\0\x0F\0\x80\0\x03\0\x70cmap"                   => "font/ttf",
        "OTTO\0\x0C\0\x80\0\x03\0\x40CFF "                   => "font/otf",
        "wOFF\0\x01\0\0"                                     => "font/woff",
        "wOF2\0\x01\0\0"                                     => "font/woff2",
        "ttcf\0\x01\0\0\0\0\0\x02"                           => "font/collection",
        eot                                                  => "application/vnd.ms-fontobject",
        eot_v1                                               => "application/vnd.ms-fontobject",
        eot_v22                                              => "application/vnd.ms-fontobject",
        eot_v2x                                              => "application/vnd.ms-fontobject",
        eot_be                                               => nil,
        "\0\x01\0\0\0\x10\x01\0\0\x04\0\x0C\x01\x02\x03\x04" => nil,
      })
    end

    it "tells the mime type of the more formats, added later" do
      sgi = Bytes[0x01, 0xDA, 0x00, 0x01, 0x00, 0x03, 0x00, 0x40, 0x00, 0x40, 0x00, 0x03]
      xwd = Bytes[0, 0, 0, 0x6C, 0, 0, 0, 7, 0, 0, 0, 2, 0, 0, 0, 24]
      pcx = Bytes.new(128).tap do |data|
        Bytes[0x0A, 0x05, 0x01, 0x08].copy_to(data)
        # The far bounds of the image (63, 63), its reserved byte left non-zero
        Bytes[0x3F, 0x00, 0x3F, 0x00].copy_to(data + 8)
        data[64] = 0xFF
        # Of 3 color planes, 64 bytes per line
        Bytes[0x03, 0x40, 0x00].copy_to(data + 65)
      end
      # ...unlike the ones of no color planes, or of the odd bytes per line
      pcx_planeless = pcx.dup.tap { |data| data[65] = 0 }
      pcx_odd = pcx.dup.tap { |data| data[66] = 0x41 }
      mod = "Song#{"\0" * 1076}M.K."
      it_tells({
        sgi                                                                                          => "image/x-sgi",
        xwd                                                                                          => "image/x-xwindowdump",
        pcx                                                                                          => "image/vnd.zbrush.pcx",
        pcx_planeless                                                                                => nil,
        pcx_odd                                                                                      => nil,
        "#define image_width 16\n#define image_height 16\n"                                          => "image/x-bitmap",
        mod                                                                                          => "audio/x-mod",
        "Extended Module: Song"                                                                      => "audio/x-xm",
        "#{"\0" * 44}SCRM"                                                                           => "audio/x-s3m",
        "IMPMSong"                                                                                   => "audio/x-it",
        ".ra\xFD\0\x04"                                                                              => "audio/vnd.rn-realaudio",
        "[playlist]\nFile1=http://example.org/stream\n"                                              => "audio/x-scpls",
        "\xEF\xBB\xBF[Script Info]\r\nScriptType: v4.00+\r\n"                                        => "text/x-ssa",
        "hsqs\x04\0\0\0"                                                                             => "application/vnd.squashfs",
        "sqsh\0\0\0\x04"                                                                             => "application/vnd.squashfs",
        "\x1A\0-lh5-\x10\0\0\0"                                                                      => "application/x-lha",
        Bytes[0x60, 0xEA, 0x28, 0x00, 0x1E, 0x07, 0x01, 0x00, 0x00, 0x00, 0x02]                      => "application/x-arj",
        "\0\0\0\0\0\0\0**ACE**"                                                                      => "application/x-ace-compressed",
        "StuffIt (c)1997-2002"                                                                       => "application/x-stuffit",
        "SIT!\0\x02\0\0\x10\0rLau"                                                                   => "application/x-stuffit",
        "MSWIM\0\0\0\xD0\0\0\0"                                                                      => "application/x-ms-wim",
        "%!PS-AdobeFont-1.0: Times-Roman 001.002\n"                                                  => "application/x-font-type1",
        "\x80\x01\xE4\x16\0\0%!PS-AdobeFont-1.0"                                                     => "font/x-postscript-pfb",
        "STARTFONT 2.1\n"                                                                            => "application/x-font-bdf",
        "\x01fcp\x0B\0\0\0"                                                                          => "application/x-font-pcf",
        "\x89HDF\r\n\x1A\n\0\0"                                                                      => "application/x-hdf5",
        "CDF\x01\0\0\0\x0A"                                                                          => "application/x-netcdf",
        "BLENDER-v300"                                                                               => "application/x-blender",
        "RIFF\x24\0\0\0ACONLIST"                                                                     => "application/x-navi-animation",
        "From alice@example.org Mon Jan  1 00:00:00 2024\nReturn-Path: <alice@example.org>\n"        => "application/mbox",
        Samples.zip_entry("[Content_Types].xml") + Samples.zip_entry("3D/3dmodel.model")             => "model/3mf",
        Samples.zip_entry("FixedDocumentSequence.fdseq") + Samples.zip_entry("Documents/1/doc.fdoc") => "application/vnd.ms-xpsdocument",
        Samples.zip_entry("scene.usdc", "PXR-USDC")                                                  => "model/vnd.usdz+zip",
        %(<tt xmlns="http://www.w3.org/ns/ttml" xml:lang="en">)                                      => "application/ttml+xml",
        %(<?xml version="1.0"?>\n<MPD xmlns="urn:mpeg:dash:schema:mpd:2011" type="static">)          => "application/dash+xml",
        %(<smil xmlns="http://www.w3.org/ns/SMIL">)                                                  => "application/smil+xml",
        %(<playlist version="1" xmlns="http://xspf.org/ns/0/">)                                      => "application/xspf+xml",
        %(<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">)           => "application/xslt+xml",
        %(<math xmlns="http://www.w3.org/1998/Math/MathML">)                                         => "application/mathml+xml",
        # Alike, but of other formats (or no formats at all)
        "From the desk of Alice\nHello, Bob!\n"   => nil,
        "#define DEBUG 1\n"                       => nil,
        Bytes[0x01, 0xDA, 0x02, 0x01, 0x00, 0x03] => nil,
        # Of another file type, a zero-sized image, or the far bounds preceding
        # the near ones (unlike the zero ones, of a 1x1 image)
        Bytes[0x60, 0xEA, 0x28, 0x00, 0x1E, 0x07, 0x01, 0x00, 0x00, 0x00, 0x03] => nil,
        Bytes[0x01, 0xDA, 0x00, 0x01, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00]       => nil,
        Bytes[0x0A, 0x05, 0x01, 0x08, 5, 0, 0, 0, 1, 0, 0, 0]                   => nil,
        Bytes[0x0A, 0x05, 0x01, 0x08, 0, 0, 0, 0, 0, 0, 0, 0]                   => "image/vnd.zbrush.pcx",
        Bytes[0x60, 0xEA, 0x28, 0x00, 0x05, 0x07]                               => nil,
        "\x1A\0-lh5_\x10"                                                       => nil,
        %(<playlist name="Favourites">)                                         => nil,
      })
    end

    it "tells the mime type of the formats named by libmagic" do
      wave64 = Bytes[0x72, 0x69, 0x66, 0x66, 0x2E, 0x91, 0xCF, 0x11, 0xA5, 0xD6, 0x28, 0xDB, 0x04, 0xC1, 0x00, 0x00] +
               Bytes.new(8) +
               Bytes[0x77, 0x61, 0x76, 0x65, 0xF3, 0xAC, 0xD3, 0x11, 0x8C, 0xD1, 0x00, 0xC0, 0x4F, 0x8E, 0xDB, 0x8A]
      it_tells({
        wave64                                         => "audio/x-w64",
        wave64[0, 24]                                  => nil,
        "bplist00\xD1\x01\x02_\x10\x0FWebMainResource" => "application/x-webarchive",
        "bplist00\xD4\x01\x02\x03\x04"                 => "application/x-bplist",
        "conectix\0\0\0\x02\0\x01\0\0"                 => "application/x-vhd-disk",
        "\x93NUMPY\x01\0v\0{'descr'"                   => "application/x-numpy-data",
        "PACK\0\0\0\x02\0\0\0\x03"                     => "application/x-git",
        # Quake packs, sharing the magic number, with a little-endian offset
        "PACK\x40\x1F\0\0\x20\0\0\0" => nil,
        "ER\x02\0\0\0\x10\0"         => "application/x-apple-diskimage",
        "ER\x08\0\0\0\x10\0"         => "application/x-apple-diskimage",
        "ERROR: something failed\n"  => nil,
        "ER\x02\x01\0\0"             => nil,
        # GEDCOM encoded as UTF-16, in either byte order, with and without the
        # byte order mark (encoded rather than spelled out byte by byte)
        "\xFF\xFE".to_slice + "0 HEAD\r\n".encode("UTF-16LE") => "text/vnd.familysearch.gedcom",
        "\xFE\xFF".to_slice + "0 HEAD\r\n".encode("UTF-16BE") => "text/vnd.familysearch.gedcom",
        "0 HEAD\r\n".encode("UTF-16LE")                       => "text/vnd.familysearch.gedcom",
        "0 HEAD\r\n".encode("UTF-16BE")                       => "text/vnd.familysearch.gedcom",
      })
    end

    it "tells the markup formats encoded as UTF-16 by the root element" do
      utf16le = ->(text : String) { "\xFF\xFE".to_slice + text.encode("UTF-16LE") }
      utf16be = ->(text : String) { "\xFE\xFF".to_slice + text.encode("UTF-16BE") }
      it_tells({
        utf16le.call(%(<?xml version="1.0" encoding="utf-16"?>\n<!-- Generator -->\n<svg>)) => "image/svg+xml",
        utf16be.call(%(<?xml version="1.0" encoding="utf-16"?>\n<svg>))                     => "image/svg+xml",
        utf16le.call(%(<?xml version="1.0"?>\n<root/>))                                     => "application/xml",
        utf16le.call(%(<!DOCTYPE html>\n<html>))                                            => "text/html",
        # The root element following a non-ASCII character, and no markup at all
        utf16le.call(%(<?xml version="1.0"?>\n<!-- Zażółć -->\n<svg>)) => "application/xml",
        utf16le.call("Hello")                                          => nil,
      })
    end

    it "tells EOT apart from TrueType, sharing its leading bytes" do
      # Its size (256, little-endian) coming first, alike the TrueType magic
      eot = Bytes.new(256).tap do |data|
        Bytes[0x00, 0x01, 0x00, 0x00].copy_to(data)
        # Followed by the size of the font data
        Bytes[0xC8, 0x00, 0x00, 0x00].copy_to(data + 4)
        Bytes[0x01, 0x00, 0x02, 0x00].copy_to(data + 8)
        "LP".to_slice.copy_to(data + 34)
      end
      MimeMagic.from_data?(eot).should eq "application/vnd.ms-fontobject"
    end

    it "tells the OLE compound files by their first sector, past the header" do
      word = Bytes[0xEC, 0xA5, 0xC1, 0x00]
      version3 = Samples.ole_file(sector: 7, first_sector: word)
      # The sectors being 4096 bytes long, the offset 512 lies in the header
      version4 = Samples.ole_file(sector: 7, first_sector: word).tap { |data| data[30] = 12 }
      MimeMagic.from_data?(version3).should eq "application/msword"
      MimeMagic.from_data?(version4).should eq "application/x-ole-storage"
    end

    it "tells the mime type of the markup formats by the root element" do
      it_tells({
        %(<svg xmlns="http://www.w3.org/2000/svg">)                                                    => "image/svg+xml",
        %(\xEF\xBB\xBF\n  <svg width="10">)                                                            => "image/svg+xml",
        %(<svg:svg xmlns:svg="http://www.w3.org/2000/svg">)                                            => "image/svg+xml",
        %(<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN">)                                             => "image/svg+xml",
        %(<?xml version="1.0" encoding="UTF-8"?>\n<svg>)                                               => "image/svg+xml",
        %(<?xml version="1.0"?>\n<?xml-stylesheet href="a.css"?>\n<svg>)                               => "image/svg+xml",
        %(<!-- Created with Inkscape -->\n<svg>)                                                       => "image/svg+xml",
        %(<!-- <b>Bold</b> -->\n<svg>)                                                                 => "image/svg+xml",
        %(<?xml version="1.0"?>\n<!-- Generator: Adobe -->\n#{" " * 100}<svg>)                         => "image/svg+xml",
        %(<?xml version="1.0"?><rss version="2.0">)                                                    => "application/rss+xml",
        %(<feed xmlns="http://www.w3.org/2005/Atom">)                                                  => "application/atom+xml",
        %(<kml xmlns="http://www.opengis.net/kml/2.2">)                                                => "application/vnd.google-earth.kml+xml",
        %(<gpx version="1.1" creator="GPS">)                                                           => "application/gpx+xml",
        %(<TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">) => "application/vnd.garmin.tcx+xml",
        %(<?xml version="1.0"?><COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema">)         => "model/vnd.collada+xml",
        %(<X3D profile="Interchange" version="3.3">)                                                   => "model/x3d+xml",
        %(<xliff version="1.2" xmlns="urn:oasis:names:tc:xliff:document:1.2">)                         => "application/xliff+xml",
        %(<xfdf xmlns="http://ns.adobe.com/xfdf/" xml:space="preserve">)                               => "application/xfdf",
        %(<amf unit="millimeter">)                                                                     => "application/x-amf",
        %(<Ontology xmlns="http://www.w3.org/2002/07/owl#" ontologyIRI="x">)                           => "application/owl+xml",
        %(<model unit="millimeter" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02">) => "application/vnd.ms-package.3dmanufacturing-3dmodel+xml",
        %(<bom xmlns="http://cyclonedx.org/schema/bom/1.5" version="1">)                               => "application/vnd.cyclonedx+xml",
        # The generic names, lacking the namespace of the format
        %(<?xml version="1.0"?><model unit="millimeter">)                     => "application/xml",
        %(<Ontology>)                                                         => nil,
        %(<?xml version="1.0"?>\n<root/>)                                     => "application/xml",
        %(<?xml version="1.0"?>\n<feed>)                                      => "application/xml",
        %(<?xml version="1.0"?>\n<!-- unterminated)                           => "application/xml",
        %(<!DOCTYPE html>\n<html lang="en">)                                  => "text/html",
        %(<html><svg></svg></html>)                                           => "text/html",
        %(  <BODY>)                                                           => "text/html",
        %(<p>Hello</p>)                                                       => "text/html",
        %(<!-- <svg> -->\n<html>)                                             => "text/html",
        %(<?xml version="1.0"?>\n<html><svg>)                                 => "text/html",
        %(<?xml version="1.0"?>\n<html xmlns="http://www.w3.org/1999/xhtml">) => "application/xhtml+xml",
        "\xFF\xFE<\0?\0x\0m\0l\0 \0v\0"                                       => "application/xml",
        "\xFE\xFF\0<\0?\0x\0m\0l\0 "                                          => "application/xml",
        %(<?php echo "Hello";)                                                => "text/x-php",
        %(<? echo "Hello";)                                                   => "text/x-php",
        # Of other (or no) root elements
        %(<feed>)                  => nil,
        %(<svgx>)                  => nil,
        %(<!-- unterminated <svg>) => nil,
        "   "                      => nil,
      })
    end

    it "tells the markup formats by the namespace of the root element" do
      soap = "http://www.w3.org/2003/05/soap-envelope"
      xhtml = "http://www.w3.org/1999/xhtml"
      it_tells({
        %(<Envelope xmlns="#{soap}"/>)                                => "application/soap+xml",
        %(<s:Envelope xmlns="urn:other" xmlns:s="#{soap}"/>)          => "application/soap+xml",
        %(<s:Envelope\n  xmlns:a = "urn:a"\n  xmlns:s = '#{soap}'\n>) => "application/soap+xml",
        %(<Envelope title="a > b / c" xmlns="#{soap}">)               => "application/soap+xml",
        %(<html hidden lang=en xmlns=#{xhtml}>)                       => "application/xhtml+xml",
        %(<h:html xmlns:h="#{xhtml}">)                                => "application/xhtml+xml",
        # The ones followed by the version, unlike the others
        %(<bom xmlns="http://cyclonedx.org/schema/bom/1.6">) => "application/vnd.cyclonedx+xml",
        %(<MPD xmlns="urn:mpeg:dash:schema:mpd:2011">)       => "application/dash+xml",
        %(<Envelope xmlns="#{soap}-extra"/>)                 => nil,
        %(<html xmlns="#{xhtml}-extra">)                     => "text/html",
        # Cut short within the namespace, which might be a longer one
        %(<Envelope xmlns="#{soap}) => nil,
        # ...or within the name of the root element, or being a non-ASCII one
        %(<?xml version="1.0"?><Envel)    => "application/xml",
        %(<?xml version="1.0"?><książka>) => "application/xml",
        %(<Envel)                         => nil,
        # Declared, but not the one of the root element
        %(<Envelope xmlns="urn:other" xmlns:s="#{soap}"/>)   => nil,
        %(<s:Envelope xmlns="#{soap}" xmlns:s="urn:other"/>) => nil,
        %(<s:Envelope xmlns="#{soap}"/>)                     => nil,
        %(<Envelope about="#{soap}"/>)                       => nil,
        %(<Envelope about='xmlns="#{soap}"'/>)               => nil,
        %(<Envelope><a xmlns="#{soap}"/>)                    => nil,
        %(<Envelope xmlns="urn:x?#{soap}"/>)                 => nil,
        %(<html xmlns:h="#{xhtml}">)                         => "text/html",
        %(<Envelope xmlns)                                   => nil,
        %(<Envelope xmlns=)                                  => nil,
        %(<Envelope xmlns=")                                 => nil,
      })
    end

    it "tells the mime type of the text formats" do
      it_tells({
        "#!/bin/sh\necho"                                                             => "text/x-shellscript",
        "#!/usr/bin/env bash\n"                                                       => "text/x-shellscript",
        "#! /usr/bin/env -S python3 -u\n"                                             => "text/x-python",
        "#!/usr/bin/python3.12\n"                                                     => "text/x-python",
        "#!/usr/bin/perl5.30 -w\n"                                                    => "text/x-perl",
        "#!/usr/local/bin/ruby\r\n"                                                   => "text/x-ruby",
        "#!/usr/bin/env crystal\n"                                                    => "text/x-crystal",
        "#!/usr/bin/env node\n"                                                       => "text/javascript",
        "#!/usr/bin/env LUA_PATH=./?.lua lua5.4\n"                                    => "text/x-lua",
        "#!/usr/bin/tclsh8.6\n"                                                       => "text/tcl",
        "BEGIN:VCARD\r\nVERSION:4.0\r\n"                                              => "text/vcard",
        "begin:vcard\n"                                                               => "text/vcard",
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n"                                          => "text/calendar",
        "#EXTM3U\n#EXTINF:123,Song\n"                                                 => "application/vnd.apple.mpegurl",
        "0 HEAD\n1 SOUR PAF\n"                                                        => "text/vnd.familysearch.gedcom",
        "WEBVTT\n\n00:00.000 --> 00:01.000\n"                                         => "text/vtt",
        "\xEF\xBB\xBFWEBVTT - Title\n"                                                => "text/vtt",
        "WEBVTT"                                                                      => "text/vtt",
        "1\n00:00:01,000 --> 00:00:02,500\nHi\n"                                      => "application/x-subrip",
        "1\r\n00:00:01,000 --> 00:00:02,500\r\n"                                      => "application/x-subrip",
        "Received: from mx.example.org\r\nReceived: from relay\r\n"                   => "message/rfc822",
        "From: <Saved by Blink>\r\nSnapshot-Content-Location: x\r\nSubject: Page\r\n" => "message/rfc822",
        "Return-Path: <user@example.org>\nDelivered-To: user@example.org\n"           => "message/rfc822",
        # Of other interpreters, or the text alike
        "#!/usr/bin/env\n"                   => nil,
        "#!/usr/bin/unknown\n"               => nil,
        "WEBVTTX\n"                          => nil,
        "1\n00:00:01.000 --> 00:00:02.500\n" => nil,
        "Subject: Hello\n"                   => nil,
        "From: Alice\nHello, Bob!\n"         => nil,
        "BEGIN:VCARDS\n"                     => nil,
      })
    end

    it "tells the mime type of the popular formats, missing so far" do
      nintendo_logo = "\x24\xFF\xAE\x51\x69\x9A\xA2\x21"
      gameboy = Bytes.new(336).tap do |data|
        Bytes[0xCE, 0xED, 0x66, 0x66, 0xCC, 0x0D, 0x00, 0x0B, 0x03, 0x73, 0x00, 0x83, 0x00, 0x0C, 0x00, 0x0D].copy_to(data + 260)
      end
      certificate = Bytes[0x30, 0x82, 0x03, 0x4F, 0x30, 0x82, 0x02, 0x37, 0xA0, 0x03, 0x02, 0x01, 0x02, 0x02, 0x09]
      visio = Bytes[0x14, 0x1A, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46]
      project = Bytes[0x3A, 0x8F, 0xB7, 0x74, 0xC8, 0xC8, 0xD1, 0x11, 0xBE, 0x11, 0x00, 0xC0, 0x4F, 0xB6, 0xFA, 0xF1]
      it_tells({
        # Images
        "\x01\0\0\0\x6C\0\0\0#{"\0" * 32} EMF\0\0\x01\0" => "image/emf",
        "\x01\0\x09\0\0\x03\x10\x01\0\0"                 => "image/wmf",
        "FORM\0\0\x10\0ILBMBMHD"                         => "image/x-ilbm",
        "FORM\0\0\x10\0PBM BMHD"                         => "image/x-ilbm",
        "Xcur\x10\0\0\0\0\0\x01\0"                       => "image/x-xcursor",
        "\x13\xAB\xA1\x5C\x04\x04\x01"                   => "image/astc",
        "farbfeld\0\0\0\x10\0\0\0\x10"                   => "image/x-farbfeld",
        "farbfeld is an image format."                   => nil,
        "farbfeld\0\0\0\x10"                             => nil,
        "#FIG 3.2\nLandscape\n"                          => "image/x-xfig",
        # Audio
        "RIFF\x24\0\0\0sfbkLIST"             => "audio/soundfont",
        "RIFF\x24\0\0\0DLS colh"             => "audio/dls",
        "PSID\0\x02\0\x7C"                   => "audio/prs.sid",
        "RSID\0\x02\0\x7C"                   => "audio/prs.sid",
        "\0\0\0\x18ftypaax \0\0\0\0M4B mp42" => "audio/vnd.audible.aax",
        "\0\0\0\x18ftypaaxc\0\0\0\0M4A mp42" => "audio/vnd.audible.aaxc",
        # Archives and compressed data
        "\xFF\x06\0\0sNaPpY\0"                                                 => "application/x-snappy-framed",
        "BZ3v1\0\0\x10\0"                                                      => "application/vnd.bzip3",
        "SZDD\x88\xF0\x27\x33A"                                                => "application/x-ms-compress-szdd",
        "!<thin>\n/"                                                           => "application/x-archive",
        "flatpak\0\x01\0\x89\xE5"                                              => "application/vnd.flatpak",
        "BSDIFF40\0\0"                                                         => "application/x-bsdiff",
        "MComprHD\0\0\0\x7C"                                                   => "application/x-mame-chd",
        "ZIM\x04\x06\0"                                                        => "application/x-openzim",
        "d13:announce-listll"                                                  => "application/x-bittorrent",
        "d4:infod6:length"                                                     => "application/x-bittorrent",
        "\0\x05\x16\0\0\x02\0\0Mac OS X"                                       => "application/applefile",
        "\0\x05\x16\x07\0\x02\0\0Mac OS X"                                     => "application/applefile",
        "(This file must be converted with BinHex 4.0)\r\n\r\n:"               => "application/mac-binhex40",
        Samples.zip_entry("Payload/") + Samples.zip_entry("Payload/App.app/")  => "application/x-ios-app",
        Samples.zip_entry("Payload/") + Samples.zip_entry("Payload/notes.txt") => "application/zip",
        Samples.zip_entry("Payload/backup/Test.app/readme.txt")                => "application/zip",
        Samples.zip_entry("Payload/.app/a")                                    => "application/zip",
        # Led by the metadata of the archive, unlike the documents and the Java archives
        Samples.zip_entry("META-INF/") + Samples.zip_entry("Payload/App.app/a")                            => "application/x-ios-app",
        Samples.zip_entry("META-INF/com.apple.ZipMetadata.plist") + Samples.zip_entry("Payload/App.app/a") => "application/x-ios-app",
        Samples.zip_entry("META-INF/MANIFEST.MF") + Samples.zip_entry("Payload/App.app/a")                 => "application/java-archive",
        Samples.zip_entry("META-INF/", extra: "\xFE\xCA\0\0") + Samples.zip_entry("Payload/App.app/a")     => "application/java-archive",
        Samples.zip_entry("word/document.xml") + Samples.zip_entry("Payload/App.app/a")                    => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        # Documents, certificates and keys
        "ISO-10303-21;\nHEADER;"                       => "model/step",
        "#VRML V2.0 utf8\n"                            => "model/vrml",
        "#usda 1.0\n("                                 => "model/vnd.usda",
        "ASTM-E57\x01\0\0\0"                           => "model/e57",
        "\xF7\x02\x01\x83\x92\xC0\x1C\x3B\0\0"         => "application/x-dvi",
        "?_\x03\0\xE4\x05\0\0"                         => "application/winhlp",
        "*PPD-Adobe: \"4.3\"\n"                        => "application/vnd.cups-ppd",
        "\x03\xD9\xA2\x9A\x65\xFB\x4B\xB5\x03\0"       => "application/x-keepass",
        "\x03\xD9\xA2\x9A\x67\xFB\x4B\xB5\x01\0"       => "application/x-keepass2",
        "PuTTY-User-Key-File-3: ssh-ed25519\r\n"       => "application/x-putty-private-key",
        "-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnN" => "text/x-ssh-private-key",
        "ssh-rsa AAAAB3NzaC1yc2E alice@example.org"    => "text/x-ssh-public-key",
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5"             => "text/x-ssh-public-key",
        "ecdsa-sha2-nistp256 AAAAE2VjZHNh"             => "text/x-ssh-public-key",
        certificate                                    => "application/pkix-cert",
        # ...unlike the other nested sequences, or cut short of the version
        certificate[0, 8]                             => nil,
        certificate.dup.tap { |data| data[8] = 0x02 } => nil,
        Samples.ole_file(visio)                       => "application/vnd.visio",
        Samples.ole_file(project)                     => "application/vnd.ms-project",
        Samples.ole_file(streams: ["VisioDocument"])  => "application/vnd.visio",
        # Data
        "MATLAB 5.0 MAT-file, Platform: GLNXA64" => "application/x-matlab-data",
        "\x0E\x03\x13\x01\0\xC8"                 => "application/x-hdf",
        "CDF\x05\0\0\0\0"                        => "application/x-netcdf",
        "\x89MCAP0\r\n\x01"                      => "application/vnd.mcap",
        "PMTiles\x03\x7F\0"                      => "application/vnd.pmtiles",
        "fgb\x03fgb\x01"                         => "application/vnd.fgb",
        "LPKSHHRH\0\0\0\0"                       => "application/x-linux-journal",
        # Executables and ROMs
        "\x7FELF\x02\x01\x01\0AI\x02\0\0\0\0\0\x02\0" => "application/vnd.appimage",
        "Microsoft C/C++ MSF 7.00\r\n\x1ADS\0\0\0"    => "application/x-ms-pdb",
        gameboy                                       => "application/x-gameboy-rom",
        gameboy.dup.tap { |data| data[323] = 0x80 }   => "application/x-gameboy-color-rom",
        gameboy[0, 300]                               => "application/x-gameboy-rom",
        "\x2E\0\0\xEA#{nintendo_logo}"                => "application/x-gba-rom",
        "GAME#{"\0" * 188}#{nintendo_logo}"           => "application/vnd.nintendo.nitro.rom",
        "\x80\x37\x12\x40\0\0\0\x0F"                  => "application/x-n64-rom",
        "\x37\x80\x40\x12\0\0\x0F\0"                  => "application/x-n64-rom",
        "\x40\x12\x37\x80\x0F\0\0\0"                  => "application/x-n64-rom",
        "#{"\0" * 256}SEGA MEGA DRIVE "               => "application/x-genesis-rom",
        "#{"\0" * 256}SEGA GENESIS    "               => "application/x-genesis-rom",
      })
    end

    it "tells the Apple Wallet passes by the identifier of the pass type" do
      json = %({"formatVersion": 1, "passTypeIdentifier": "pass.com.example.card", "generic": {}})
      icon = Samples.zip_entry("icon.png", "abc")
      signature = Samples.zip_entry("manifest.json", "{}") + Samples.zip_entry("signature", "0")
      streamed = Samples.zip_entry("pass.json", json, flags: 8, compressed_size: 0)
      deflated = String.new(Samples.deflated_zip_entry("pass.json", json))
      other = Samples.zip_entry("pass.json", "{}")
      streamed_other = Samples.zip_entry("pass.json", "{}", flags: 8, compressed_size: 0) + Samples.zip_data_descriptor(2)
      docm = "application/vnd.ms-word.document.macroEnabled"
      content_types = Samples.zip_entry("[Content_Types].xml", Samples.content_types("#{docm}.main+xml"))
      {
        Samples.zip_entry("pass.json", json)                              => "application/vnd.apple.pkpass",
        icon + Samples.zip_entry("pass.json", json) + signature           => "application/vnd.apple.pkpass",
        signature + icon + Samples.zip_entry("pass.json", json)           => "application/vnd.apple.pkpass",
        streamed + Samples.zip_data_descriptor(json.bytesize) + signature => "application/vnd.apple.pkpass",
        deflated                                                          => "application/vnd.apple.pkpass",
        # Cut short past the identifier, or before it
        Samples.zip_entry("pass.json", json)[0, 95] => "application/vnd.apple.pkpass",
        Samples.zip_entry("pass.json", json)[0, 50] => "application/zip",
        # Unlike the other archives having such an entry, or a pass within a folder
        Samples.zip_entry("pass.json")                                                    => "application/zip",
        Samples.zip_entry("pass.json", %({"user": "alice"})) + Samples.zip_entry("a.txt") => "application/zip",
        Samples.zip_entry("Example.pass/pass.json", json)                                 => "application/zip",
        # ...even if following the streamed one, the end of which isn't told
        streamed_other + Samples.zip_entry("Example.pass/pass.json", json) => "application/zip",
        # The identifier being neither a key, nor the one of a pass
        Samples.zip_entry("pass.json", %({"fields":["passTypeIdentifier"]}))                              => "application/zip",
        Samples.zip_entry("pass.json", %({"passTypeIdentifier": "string"}))                               => "application/zip",
        Samples.zip_entry("pass.json", %({"a": "passTypeIdentifier", "passTypeIdentifier"\n:\t"pass.a"})) => "application/vnd.apple.pkpass",
        # Neither hiding the formats told by the other entries, nor hidden by them
        other + content_types                                                                       => "#{docm}.12",
        other + Samples.zip_entry("classes.dex")                                                    => "application/vnd.android.package-archive",
        Samples.zip_entry("[Content_Types].xml", "<Types/>") + Samples.zip_entry("pass.json", json) => "application/vnd.apple.pkpass",
        # Deflated, cut short past the identifier
        deflated.byte_slice(0, deflated.bytesize - 4) => "application/vnd.apple.pkpass",
      }.each do |data, type|
        MimeMagic.from_data?(data.to_slice).should eq(type), data.inspect
      end
    end

    it "tells the mime type of the popular text formats, missing so far" do
      it_tells({
        "diff --git a/README.md b/README.md\n"      => "text/x-diff",
        "\\documentclass[a4paper]{article}\n"       => "text/x-tex",
        "\\documentclass{article}"                  => "text/x-tex",
        "\\input texinfo\n"                         => "text/x-texinfo",
        ".\\\" Copyright (c) 1990\n.Dd May 1\n"     => "text/troff",
        "'\\\" t\n.TH LS 1\n"                       => "text/troff",
        "%YAML 1.2\n---\n"                          => "application/yaml",
        "[Event \"Rated game\"]\n[Site \"?\"]\n"    => "application/vnd.chess-pgn",
        "@echo off\r\nsetlocal\r\n"                 => "text/x-msdos-batch",
        "@ECHO OFF\r\n"                             => "text/x-msdos-batch",
        "[Desktop Entry]\nType=Application\n"       => "application/x-desktop",
        "[InternetShortcut]\r\nURL=https://a.org\n" => "application/x-mswinurl",
        "[Unit]\nDescription=Service\n"             => "text/x-systemd-unit",
        "[Flatpak Ref]\nName=org.gnome.gedit\n"     => "application/vnd.flatpak.ref",
        "#!/usr/bin/awk -f\n"                       => "text/x-awk",
        "#!/usr/bin/env gawk -f\n"                  => "text/x-awk",
        "#!/bin/sed -f\n"                           => "text/x-sed",
        "#!/usr/bin/env Rscript\n"                  => "text/x-r",
        "#!/usr/bin/env julia\n"                    => "text/julia",
        "#!/usr/bin/env groovy\n"                   => "text/x-groovy",
        "#!/usr/bin/env elixir\n"                   => "text/x-elixir",
        "#!/usr/bin/env escript\n"                  => "text/x-erlang",
        "#!/usr/bin/env luajit\n"                   => "text/x-lua",
        "#!/usr/bin/env pwsh\n"                     => "application/x-powershell",
        "#!/usr/bin/make -f\n"                      => "text/x-makefile",
        # The text alike
        "diff --git is a command\n"     => nil,
        "ssh-rsa keys are deprecated\n" => nil,
        "\\documentclasses\n"           => nil,
        "[Event horizon]\n"             => nil,
        "@echo offline\n"               => nil,
        "[Unit] tests\n"                => nil,
        "MATLAB 5.0 was released\n"     => nil,
      })
    end

    it "tells the diffs by their file headers" do
      it_tells({
        "--- a.txt\t2024-01-01\n+++ b.txt\t2024-01-02\n@@ -1 +1 @@\n"               => "text/x-diff",
        "diff -u a.txt b.txt\n--- a.txt\n+++ b.txt\n"                               => "text/x-diff",
        "diff --git x.c x.c\nindex 1234567..89abcde 100644\n--- x.c\n+++ x.c\n"     => "text/x-diff",
        "Index: x.c\n#{"=" * 67}\n--- x.c\t(revision 1)\n+++ x.c\t(working copy)\n" => "text/x-diff",
        # Of no hunks, i.e. a rename
        "diff --git a/x.c b/y.c\nsimilarity index 100%\n"                          => "text/x-diff",
        %(diff --git "a/caf\\303\\251.txt" b/renamed.txt\nsimilarity index 100%\n) => "text/x-diff",
        # The text alike, and the file headers not following each other
        "--- \ntitle: Hello\n+++ \n"        => nil,
        "--- a.txt\n\n+++ b.txt\n"          => nil,
        "Index: of the book\n"              => nil,
        "diff -u compares the files\nHi!\n" => nil,
      })
    end

    it "tells the INI-like formats by their leading section" do
      it_tells({
        "#  SPDX-License-Identifier: LGPL-2.1-or-later\n#\n\n[Unit]\nDescription=x\n" => "text/x-systemd-unit",
        "\n[Desktop Entry]\nType=Application\n"                                       => "application/x-desktop",
        "#!/usr/bin/env xdg-open\n[Desktop Entry]\n"                                  => "application/x-desktop",
        "; Comment\r\n[InternetShortcut] \r\nURL=https://example.org\r\n"             => "application/x-mswinurl",
        # As written by Windows, led by the properties
        "[{000214A0-0000-0000-C000-000000000046}]\r\nProp3=19,2\r\n[InternetShortcut]\r\n" => "application/x-mswinurl",
        # Of another leading section, or none
        "[Other]\n[Unit]\n" => nil,
        "Hello\n[Unit]\n"   => nil,
        # Up to 100 comments are skipped
        "#{"# Comment\n" * 100}[Unit]\n" => "text/x-systemd-unit",
        "#{"# Comment\n" * 101}[Unit]\n" => nil,
      })
    end

    it "tells the LaTeX documents by their leading command" do
      it_tells({
        "% !TEX root = main.tex\n\n\\documentclass{article}\n" => "text/x-tex",
        "  \\documentclass[a4paper]{book}"                     => "text/x-tex",
        # Of another leading command, or none
        "% Comment\n\\usepackage{a}\n\\documentclass{b}\n" => nil,
        "% Comment\nx = 1;\n"                              => nil,
        "#{"% Comment\n" * 100}\\documentclass{a}\n"       => "text/x-tex",
        "#{"% Comment\n" * 101}\\documentclass{a}\n"       => nil,
        "% Comment"                                        => nil,
      })
    end

    it "tells the manual pages by their leading macro" do
      it_tells({
        ".TH LS 1 2024-01-01\n"  => "text/troff",
        ".Dd May 1, 2024\n"      => "text/troff",
        ".so man1/ls.1\n"        => "text/troff",
        ".so files are shared\n" => nil,
        ".THE END\n"             => nil,
      })
    end

    it "tells the Mega Drive ROMs apart from the text" do
      it_tells({
        "\0\xFF\xFE\0\0\0\x02\0".ljust(256, '\0') + " SEGA GENESIS   " => "application/x-genesis-rom",
        "#{"x" * 255}\nSEGA GENESIS was sold in the US\n"              => nil,
      })
    end

    it "tells the text formats led by the UTF-8 byte order mark" do
      {
        "[Event \"Rated game\"]\n"                        => "application/vnd.chess-pgn",
        "%YAML 1.2\n"                                     => "application/yaml",
        "-----BEGIN CERTIFICATE-----\n"                   => "application/pem-certificate-chain",
        "ISO-10303-21;"                                   => "model/step",
        "diff --git a/x b/x\n"                            => "text/x-diff",
        "--- a.txt\n+++ b.txt\n"                          => "text/x-diff",
        "ID;PWXL\nE\n"                                    => "application/x-sylk",
        "@echo off\r\n"                                   => "text/x-msdos-batch",
        "[Unit]\n"                                        => "text/x-systemd-unit",
        "\\documentclass{article}"                        => "text/x-tex",
        "/* XPM */\n"                                     => "image/x-xpixmap",
        "%!PS-Adobe-3.0\n"                                => "application/postscript",
        "Hello"                                           => nil,
        "%!PS-AdobeFont-1.0: Foo\n"                       => "application/x-font-type1",
        "(This file must be converted with BinHex 4.0)\n" => "application/mac-binhex40",
        # Unlike the binary ones
        "GIF89a"           => nil,
        "fLaC"             => nil,
        "\xC5\xD0\xD3\xC6" => nil,
      }.each do |text, type|
        MimeMagic.from_data?("\uFEFF#{text}".to_slice).should eq type
      end
    end

    it "tells SYLK apart from the CSV alike" do
      {
        "B;Y2;X2", "B;X2;Y2;D0 0 1 1", "C;Y1;X1;K10", "C;K10", "C;K-1.5E+10", %(C;K"Hello; World"), "C;KTRUE", "C;K#DIV/0!",
        "F;P0;DG0G8;M255", "F;DG0G8", "F;FG0G;X1", "F;W1 1 10", "F;SDM0;X1", "F;SDLRTBSM12", "F;E",
        "NE;Ea;Fb", "NN;NName;ER1C1", "NN;NName;G;ER1C1", "NU;La;Fb", "O;L;D;V0;K47;G100 0.001", "O;G100 0.001",
        "P;PGeneral", "P;P0", "P;P#,##0.00", "P;Pdd/mm/yyyy", %(P;P"$"#,##0), "P;P_(* #,##0",
        "P;FArial;M200", "P;FArial;SB;M200", "P;FArial CE \xEA;M200", "W;N1 1 10",
      }.each do |record|
        MimeMagic.from_data?("ID;PWXL;N;E\r\n#{record}\r\nE\r\n".to_slice).should eq("application/x-sylk"), record
        # A single one isn't enough
        MimeMagic.from_data?("ID;PWXL;N;E\r\n#{record}\r\n".to_slice).should be_nil, record
      end
      it_tells({
        "ID;PWXL\nE\n" => "application/x-sylk",
        # Terminated as on the classic Mac OS
        "ID;PWXL;N;E\rP;PGeneral\rP;P0\r" => "application/x-sylk",
        "ID;Product\rB;X1 Carbon\rE\r"    => nil,
        # ...unlike the `\r` (or `\n`) within the fields
        "ID;PWXL\nC;Y1;X1;K\"a\rb\"\nE\n"       => "application/x-sylk",
        "ID;PWXL\r\nC;Y1;X1;K\"a\rb\"\r\nE\r\n" => "application/x-sylk",
        "ID;PWXL\rC;Y1;X1;K\"a\nb\"\rE\r"       => "application/x-sylk",
        "ID;Product\r"                          => nil,
        "ID;PWXL\nP;PGeneral\nC;Y1;X1;K1\n"     => "application/x-sylk",
        "ID;PWXL\n"                             => nil,
      })
      # Of the names matching the records, but not their fields
      {
        "1;20;Foo", "Bolt;20;Foo", "B;20;Foo", "B;Xylophone", "B;", "B;X1", "B;X1 Carbon", "b;x1;y1", "C;Kate", "C;K2 Mountain", "C;X1 Carbon",
        "E;", "F;20", "F;Foo", "F;P2 Pencil", "F;DG0 Shoes", "F;Eraser", "NN;Nina", "O;Other", "O;L1 Cache",
        "P;Paper", "P;P2 Pencil", "P;Phd;1", "P;PGenerals", "P;Eraser;Metal", "P;Fan;M2 Screw", "W;N1 Mask",
      }.each do |row|
        MimeMagic.from_data?("ID;Product\n#{row}\nE\n".to_slice).should be_nil, row
      end
      # ...or matching the ones of a single row
      MimeMagic.from_data?("ID;Product\nF;E\nQ;Quartz\n".to_slice).should be_nil
    end

    it "tells the less common variants of the popular formats" do
      it_tells({
        "\x01\0\x09\0\0\x01\x10\x01\0\0"                      => "image/wmf",
        "d10:created by13:uTorrent/3.50"                      => "application/x-bittorrent",
        "d13:creation datei1700000000e4:infod"                => "application/x-bittorrent",
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5" => "text/x-ssh-public-key",
        "ssh-dss AAAAB3NzaC1kc3MAAACB"                        => "text/x-ssh-public-key",
        "'\\\"\n'\\\" Copyright (c) 2001\n"                   => "text/troff",
        "@echo off \r\n"                                      => "text/x-msdos-batch",
        "#FIG 3.2  Produced by xfig version 3.2.8\n"          => "image/x-xfig",
        # The text alike
        "#FIG 1: overview\n" => nil,
      })
    end

    it "tells the mime type of the popular XML formats, missing so far" do
      it_tells({
        %(<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">)                  => "application/rdf+xml",
        %(<?xml version="1.0"?><opml version="2.0">)                                          => "text/x-opml",
        %(<!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD">\n<score-partwise version="4">) => "application/vnd.recordare.musicxml+xml",
        %(<score-timewise version="4.0">)                                                     => "application/vnd.recordare.musicxml+xml",
        %(<osm version="0.6">)                                                                => "application/vnd.openstreetmap.data+xml",
        %(<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">)                   => "application/x-fictionbook+xml",
        %(<env:Envelope xmlns:env="http://www.w3.org/2003/05/soap-envelope">)                 => "application/soap+xml",
        %(<package xmlns="http://www.idpf.org/2007/opf" version="3.0">)                       => "application/oebps-package+xml",
        %(<TEI xmlns="http://www.tei-c.org/ns/1.0">)                                          => "application/tei+xml",
        %(<sbml xmlns="http://www.sbml.org/sbml/level3/version1/core">)                       => "application/sbml+xml",
        %(<speak version="1.1" xmlns="http://www.w3.org/2001/10/synthesis">)                  => "application/ssml+xml",
        %(<vxml version="2.1">)                                                               => "application/voicexml+xml",
        %(<ink xmlns="http://www.w3.org/2003/InkML">)                                         => "application/inkml+xml",
        %(<metalink xmlns="urn:ietf:params:xml:ns:metalink">)                                 => "application/metalink4+xml",
        %(<mets:mets xmlns:mets="http://www.loc.gov/METS/">)                                  => "application/mets+xml",
        %(<mods xmlns="http://www.loc.gov/mods/v3">)                                          => "application/mods+xml",
        %(<collection xmlns="http://www.loc.gov/MARC21/slim">)                                => "application/marcxml+xml",
        %(<record xmlns="http://www.loc.gov/MARC21/slim">)                                    => "application/marcxml+xml",
        %(<sparql xmlns="http://www.w3.org/2005/sparql-results#">)                            => "application/sparql-results+xml",
        %(<jnlp spec="1.0+">)                                                                 => "application/x-java-jnlp-file",
        %(<nzb xmlns="http://www.newzbin.com/DTD/2003/nzb">)                                  => "application/x-nzb",
        %(<!DOCTYPE TS>\n<TS version="2.1" language="pl_PL">)                                 => "text/vnd.trolltech.linguist",
        # The generic names, lacking the namespace of the format
        %(<?xml version="1.0"?><collection>)                                => "application/xml",
        %(<?xml version="1.0"?><package name="a">)                          => "application/xml",
        %(<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/">) => nil,
      })
    end

    it "never raises, whatever the data" do
      random = Random.new(42)
      prefixes = [
        "", "PK\x03\x04", "\xD0\xCF\x11\xE0\xA1\xB1\x1A\xE1", "\x1A\x45\xDF\xA3", "OggS\0", "\x89PNG\r\n\x1A\n",
        "\0\0\0\x18ftypmif1", "ID3\x04\0", "MZ", "\x7FELF", "\xCA\xFE\xBA\xBE", "<?xml", "<", "#!", "BM",
        "\0\0\x01\0", "\x50\x2A\x4D\x18", "\x04\x22\x4D\x18", "RIFF", "\0\0\0\x0CjP  \r\n\x87\n", "0\x82", "1\n",
        "II*\0\x08\0\0\0", "MM\0*\0\0\0\x08", "\xFF\xFF", "\xFF\xF7", "\x04\0\0\0", "solid \n",
        Samples.zip_entry("pass.json", "{}"), Samples.zip_entry("Index/Document.iwa"), Samples.zip_entry("Index/Document.iwa", compressed_size: 512),
        String.new(Samples.deflated_zip_entry("[Content_Types].xml", "")[0, 49]),
      ]
      prefixes.each do |prefix|
        200.times do
          data = prefix.to_slice + random.random_bytes(random.rand(1200))
          MimeMagic.from_data?(data)
        end
      end
      # i.e. the NUL byte in the shebang, being no valid path
      MimeMagic.from_data?("#!/usr/bin/pe\0rl\n".to_slice).should be_nil
    end

    it "needs no more than the leading bytes" do
      data = "\0\0\0\x24ftypmif1\0\0\0\0mif1miafMA1Bavif#{"\0" * MimeMagic::HEADER_BYTESIZE}".to_slice
      MimeMagic.from_data?(data[0, MimeMagic::HEADER_BYTESIZE]).should eq "image/avif"
    end

    it "gets the more accurate, the more of the data is given" do
      padding = "x" * MimeMagic::HEADER_BYTESIZE
      png = "\x89PNG\r\n\x1A\n\0\0\0\x0DIHDR\0\0\0\x10\0\0\0\x10\x08\x06\0\0\0\x1F\xF3\xFF\x61"
      text = "\0\0\x10\0tEXt#{padding}\0\0\0\0"
      actl = "\0\0\0\x08acTL\0\0\0\x02\0\0\0\0\x0F\x0F\x0F\x0F"
      # The tag (i.e. with the cover art) being 8192 bytes long
      id3 = "ID3\x04\0\0\0\0\x40\0#{"\0" * 8192}fLaC"
      # The DOS header pointing (`e_lfanew`) past the leading bytes
      dos = "MZ#{"\0" * 22}\x40\0#{"\0" * 34}\0\x20\0\0#{"\0" * 8128}NE\0\0"
      # The manifest following a longer entry
      apk = Samples.zip_entry("res/raw/data", padding) + Samples.zip_entry("AndroidManifest.xml")
      # The primary volume descriptor following the system area (32 KiB long)
      iso = "#{"\0" * 32768}\x01CD001\x01"

      # Told by all of the data, and by its leading bytes
      {
        "#{png}#{text}#{actl}"                           => {"image/apng", "image/png"},
        %(<!-- #{padding} -->\n<svg>)                    => {"image/svg+xml", nil},
        %(<?xml version="1.0"?><!-- #{padding} --><svg>) => {"image/svg+xml", "application/xml"},
        id3                                              => {"audio/flac", "audio/mpeg"},
        dos                                              => {"application/x-dosexec", "application/vnd.microsoft.portable-executable"},
        apk                                              => {"application/vnd.android.package-archive", "application/zip"},
        iso                                              => {"application/vnd.efi.iso", nil},
        # The header of PDF being expected within the first 1024 bytes
        "#{"\x01" * 1024}%PDF-1.7" => {nil, nil},
      }.each do |data, (type, header_type)|
        MimeMagic.from_data?(data.to_slice).should eq type
        MimeMagic.from_data?(data.to_slice[0, Math.min(data.bytesize, MimeMagic::HEADER_BYTESIZE)]).should eq header_type
        MimeMagic.from_data?(IO::Memory.new(data)).should eq header_type
        MimeMagic.from_data?(IO::Memory.new(data), limit: data.bytesize).should eq type
      end
    end

    it "doesn't mistake the text for the formats of the magic numbers within it" do
      # Found at the start of the lines of the real text files
      # (`ustar` of `mustard` at the offset 257, within the 512 bytes long header)
      words = "mist-clad\nmist-covered\n".ljust(255, 'x') + "\nmustard\n" + "mist-enshrouded\n" * 20
      [
        "caffoy paper\nCaffre cat\ncage antenna\n",
        words,
        "\t}\n\tfree_data(data);\n\t/* *INDENT-EQLS* */\n",
        "\n#ifndef _WX_WXSTRINGIMPL_H__\n#define _WX_WXSTRINGIMPL_H__\n",
        %(    {"%!PS-AdobeFont-1".to_slice, "application/x-font-type1"},\n),
        %(    {10, "rLau".to_slice, "application/x-stuffit"},\n),
      ].each do |text|
        MimeMagic.from_data?(text.to_slice).should be_nil
      end
    end

    it "doesn't mistake the binary data for the formats of the magic numbers within it" do
      mp3_frame = Bytes[0xFF, 0xFB, 0x90, 0x64] + Bytes.new(413)
      adts_frame = Bytes[0xFF, 0xF1, 0x50, 0x80, 0x04, 0x1F, 0xFC] + Bytes.new(25)
      # Found at the random offsets of the real files (i.e. of the audio
      # samples of AIFF, or the image data of TIFF), unlike the valid headers
      it_tells({
        Bytes[0x00, 0x00, 0x01, 0x00, 0x00, 0x02, 0xFF, 0xFF, 0xFF, 0x00, 0x00, 0x09, 0x00, 0x00, 0x00, 0x00] => nil,
        Bytes[0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x10, 0x10, 0x00, 0x00, 0x07, 0x00, 0x20, 0x00, 0x00, 0x00] => nil,
        Bytes[0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x10, 0x10, 0x00, 0x00, 0x01, 0x00, 0x20, 0x00, 0x68, 0x04] => "image/vnd.microsoft.icon",
        Bytes[0x00, 0x01, 0x00, 0x00, 0x00, 0x2C, 0x00, 0x00, 0x00, 0x00, 0x32, 0x30, 0x32, 0x30, 0x3A, 0x30] => nil,
        Bytes[0x00, 0x01, 0x00, 0x00, 0x00, 0x15, 0x01, 0x00, 0x00, 0x04, 0x01, 0x40, 0x4F, 0x53, 0x2F, 0x32] => "font/ttf",
        Bytes[0x00, 0x00, 0x1A, 0x00, 0x00, 0x08, 0x00, 0x00, 0x14, 0x00, 0x00, 0x11] + Bytes.new(12, 1)      => nil,
        Bytes[0x00, 0x00, 0x1A, 0x00, 0x02, 0x10, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00] + Bytes.new(12, 1)      => "application/vnd.lotus-1-2-3",
        Bytes[0xFF, 0xD8, 0xFF, 0x3E, 0xFF, 0x3E, 0xFF, 0x01]                                                 => nil,
        Bytes[0x1F, 0x9D, 0x60, 0x2D, 0x25, 0xCD]                                                             => nil,
        Bytes[0x1F, 0x9D, 0x90, 0x2D, 0x25, 0xCD]                                                             => "application/x-compress",
        Bytes[0x00, 0x00, 0x01, 0x47, 0xFF, 0xFE, 0x18, 0x00]                                                 => nil,
        Bytes[0x00, 0x00, 0x00, 0x01, 0x67, 0x64, 0x00, 0x1F]                                                 => "video/h264",
        Bytes[0x00, 0x00, 0x00, 0x01, 0x09, 0x10]                                                             => "video/h264",
        Bytes[0x00, 0x00, 0x00, 0x01, 0x09, 0x15]                                                             => nil,
        Bytes[0xFF, 0xFB, 0xF0, 0x00]                                                                         => nil,
        Bytes[0xFF, 0xFB, 0x4C, 0x00]                                                                         => nil,
        Bytes[0xFF, 0xFB, 0x90, 0x64]                                                                         => "audio/mpeg",
        Bytes[0xFF, 0xF1, 0x7C, 0x40]                                                                         => nil,
        Bytes[0xFF, 0xF1, 0x50, 0x80]                                                                         => "audio/aac",
        # Followed by the next frame (of MPEG-1 Layer III, 128 kbps and 44.1 kHz
        # being 417 bytes long, and of ADTS, 32 bytes long, as told), unlike
        # the data matching the leading frame header only
        mp3_frame + mp3_frame                 => "audio/mpeg",
        mp3_frame + Bytes[0x00] + mp3_frame   => nil,
        Bytes[0xFF, 0xFB, 0x00, 0x64]         => nil,
        adts_frame + adts_frame               => "audio/aac",
        adts_frame + Bytes[0x00] + adts_frame => nil,
        # The ADTS frame longer than its (mono) channel allows, and DV of the
        # reserved bits cleared
        Bytes[0xFF, 0xF1, 0x50, 0x41, 0xFF, 0xFF, 0xFC]       => nil,
        Bytes[0x1F, 0x07, 0x00, 0xF1, 0x00, 0x87, 0x9F, 0x9A] => nil,
      })
    end

    it "tells the formats by the less common forms of their headers" do
      # The SPIFF header (an `APP8` segment, 32 bytes long) preceding the start
      # of frame of JPEG-LS (SOF55)
      spiff = Bytes[0xFF, 0xD8, 0xFF, 0xE8, 0x00, 0x20] + "SPIFF\0".to_slice + Bytes.new(24) + Bytes[0xFF, 0xF7, 0x00, 0x0B]
      # The PE header following a long DOS stub (past `MAX_PE_HEADER_OFFSET`),
      # found within the data, or not
      mz = Bytes.new(0x10010).tap do |data|
        "MZ".to_slice.copy_to(data)
        data[0x18] = 0x40
        IO::ByteFormat::LittleEndian.encode(0x10008_u32, data + 0x3C)
        "PE\0\0".to_slice.copy_to(data + 0x10008)
      end
      # The timestamp of the leading M2TS packet matching the binary cpio magic
      m2ts = Samples.ts_packets(192, 3).tap { |data| Bytes[0x71, 0xC7].copy_to(data) }
      # ...and its leading packet a valid header of a binary cpio member as well
      # (a directory, of a 4 bytes long name), unlike the header of the next
      # member following it
      m2ts_cpio = Samples.ts_packets(192, 3).tap do |data|
        Bytes[0x71, 0xC7].copy_to(data)
        data[6] = 0x40
        data[21] = 4
        "abc\0".to_slice.copy_to(data + 26)
      end
      # The binary cpio archive of 2 members (the leading one of 3 bytes of
      # data), followed by the trailer
      cpio = Samples.binary_cpio_header("a.txt", size: 3) + "abc\0".to_slice +
             Samples.binary_cpio_header("b.txt") + Samples.binary_cpio_header("TRAILER!!!", mode: 0)
      it_tells({
        spiff         => "image/jls",
        mz            => "application/vnd.microsoft.portable-executable",
        mz[0, 0x1000] => nil,
        m2ts          => "video/mp2t",
        # ...left untold, when cut short of its 3 packets
        m2ts[0, 16]                             => nil,
        m2ts[0, 192]                            => nil,
        m2ts_cpio                               => "video/mp2t",
        m2ts_cpio[0, 192]                       => nil,
        cpio                                    => "application/x-cpio",
        cpio[0, 40]                             => "application/x-cpio",
        cpio.dup.tap { |data| data[36] = 0x00 } => nil,
        # The fill bytes preceding the markers of JPEG-LS, leading and following
        # the SPIFF header
        Bytes[0xFF, 0xD8, 0xFF, 0xFF, 0xFF, 0xF7, 0x00, 0x0B] => "image/jls",
        spiff[0, 36] + Bytes[0xFF, 0xFF] + spiff[36..]        => "image/jls",
        Bytes[0xFF, 0xD8, 0xFF, 0xFF, 0xFF]                   => "image/jpeg",
        # The `ftyp` box of the 64-bit size (`largesize`), the brand following it
        "\0\0\0\x01ftyp\0\0\0\0\0\0\0\x20avif\0\0\0\0mif1avif" => "image/avif",
        # PKCS #12 of the short-form lengths (of an empty AuthenticatedSafe)
        Bytes[0x30, 0x16, 0x02, 0x01, 0x03, 0x30, 0x11, 0x06, 0x09, 0x2A, 0x86, 0x48,
          0x86, 0xF7, 0x0D, 0x01, 0x07, 0x01, 0xA0, 0x04, 0x04, 0x02, 0x30, 0x00] => "application/pkcs12",
        # The safetensors header of the whitespace following its opening brace,
        # and the empty one
        "\x0C\0\0\0\0\0\0\0{\n  \"a\": 1}" => "application/x-safetensors",
        "\x02\0\0\0\0\0\0\0{}"             => "application/x-safetensors",
        "\x02\0\0\0\0\0\0\0{x"             => nil,
      })
    end

    it "tells the mime type of the data read from an IO" do
      io = IO::Memory.new("\0\0\0\x18ftypheic\0\0\0\0mif1heic#{"\0" * MimeMagic::HEADER_BYTESIZE * 2}")
      MimeMagic.from_data?(io).should eq "image/heic"
      io.pos.should eq MimeMagic::HEADER_BYTESIZE
    end

    it "reads up to the given limit from an IO" do
      io = IO::Memory.new("\x89PNG\r\n\x1A\n#{"\0" * 64}")
      MimeMagic.from_data?(io, limit: MimeMagic::MIN_HEADER_BYTESIZE).should eq "image/png"
      io.pos.should eq MimeMagic::MIN_HEADER_BYTESIZE

      expect_raises(ArgumentError) do
        MimeMagic.from_data?(IO::Memory.new, limit: MimeMagic::MIN_HEADER_BYTESIZE - 1)
      end
    end

    it "reads the leading bytes from an IO returning them piecemeal" do
      reader, writer = IO.pipe
      spawn do
        "FUJIFILMCCD-RAW 0201".each_char do |char|
          writer << char
          writer.flush
          Fiber.yield
        end
        writer.close
      end
      MimeMagic.from_data?(reader).should eq "image/x-fuji-raf"
    end

    it "reads from an IO shorter than the leading bytes" do
      MimeMagic.from_data?(IO::Memory.new("GIF89a")).should eq "image/gif"
      MimeMagic.from_data?(IO::Memory.new).should be_nil
    end

    it "returns nil when it can't be told" do
      # The last ones are RIFF and IFF of other formats (i.e. palettes and
      # Amiga voices), or cut short
      [
        "", "P6", "P6x", "P7 332\n", "P7\t", "preview", "II*", "FUJIFILM", "gimp xcf",
        "#!AMR", "AC9999", "Hello, World!\n", Bytes[0x00, 0x00, 0x00, 0x00, 0x00],
        "RIFF\x24\0\0\0PAL ", "RIFF\x24\0\0\0WEB", "FORM\0\0\x10\x008SVX", "RF64\xFF\xFF\xFF\xFFPAL ",
      ].each do |data|
        MimeMagic.from_data?(data.to_slice).should be_nil
      end
    end
  end
end
