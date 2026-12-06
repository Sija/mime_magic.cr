module MimeMagic
  # Mime types of the scripts, by the name of the interpreter told by their
  # shebang (stripped of the version, i.e. `python3.12`).
  private SHEBANG_TYPES = {
    "sh"      => "text/x-shellscript",
    "ash"     => "text/x-shellscript",
    "bash"    => "text/x-shellscript",
    "dash"    => "text/x-shellscript",
    "ksh"     => "text/x-shellscript",
    "mksh"    => "text/x-shellscript",
    "zsh"     => "text/x-shellscript",
    "csh"     => "text/x-shellscript",
    "tcsh"    => "text/x-shellscript",
    "fish"    => "text/x-shellscript",
    "python"  => "text/x-python",
    "ruby"    => "text/x-ruby",
    "perl"    => "text/x-perl",
    "crystal" => "text/x-crystal",
    "php"     => "text/x-php",
    "node"    => "text/javascript",
    "nodejs"  => "text/javascript",
    "lua"     => "text/x-lua",
    "tclsh"   => "text/tcl",
    "wish"    => "text/tcl",
    "tcl"     => "text/tcl",
  }

  # Mime types of the text formats, by their leading line (ignoring its
  # case).
  private TEXT_LEADING_LINES = {
    {"BEGIN:VCARD", "text/vcard"},
    {"BEGIN:VCALENDAR", "text/calendar"},
    {"#EXTM3U", "application/vnd.apple.mpegurl"},
    {"0 HEAD", "text/vnd.familysearch.gedcom"},
    {"[playlist]", "audio/x-scpls"},
    # SubStation Alpha (and the Advanced one) subtitles
    {"[Script Info]", "text/x-ssa"},
    # Windows registry exports, of Windows 95/NT 4.0, and 2000 onward
    {"REGEDIT4", "text/x-ms-regedit"},
    {"Windows Registry Editor Version 5.00", "text/x-ms-regedit"},
    # VMware virtual disks (VMDK), by their (text) descriptor
    {"# Disk DescriptorFile", "application/x-vmdk-disk"},
  }

  # Names of the e-mail headers leading the messages, as received or
  # stored (i.e. by a mail client, or a browser, as MHTML).
  private EMAIL_HEADERS = {
    "received", "return-path", "delivered-to", "message-id", "from", "to",
    "cc", "date", "subject", "relay-version", "mime-version", "content-type",
    "content-transfer-encoding", "dkim-signature", "x-received",
  }.map(&.to_slice)

  # The number of the lines following the leading one, one of which needs
  # to be an e-mail header too.
  private EMAIL_HEADER_LINES = 20

  # Format of the leading cue timing of the SubRip subtitles.
  private SRT_TIMING_REGEX = /\A\d{2}:\d{2}:\d{2},\d{3} --> \d{2}:\d{2}:\d{2},\d{3}/

  # Mime types of the Netpbm formats, by the digit following the `P` of their
  # magic number (the plain and raw variants alike, as well as PAM).
  private NETPBM_TYPES = {
    '1' => "image/x-portable-bitmap",
    '2' => "image/x-portable-graymap",
    '3' => "image/x-portable-pixmap",
    '4' => "image/x-portable-bitmap",
    '5' => "image/x-portable-graymap",
    '6' => "image/x-portable-pixmap",
    '7' => "image/x-portable-arbitrarymap",
  }

  # Returns the mime type of the scripts, told by the interpreter of their
  # shebang (i.e. `#!/bin/sh` or `#!/usr/bin/env -S python3 -u`).
  private def shebang_type(data : Bytes) : String?
    return unless match?(data, "#!".to_slice) && (line = first_line(data + 2)) && line.size < 256

    arguments = String.new(line).split

    # Not a path to look up, but text (which might contain a NUL byte)
    interpreter = arguments.shift?.try(&.rpartition('/').last)

    # i.e. `/usr/bin/env -S python3`, skipping the options and variables
    if interpreter == "env"
      interpreter = arguments.find do |argument|
        !argument.starts_with?('-') && !argument.includes?('=')
      end
    end
    return unless interpreter

    SHEBANG_TYPES[interpreter.rstrip("0123456789.")]?
  end

  # Returns the mime type of the text formats told by their leading line
  # (i.e. vCard or iCalendar), see `TEXT_LEADING_LINES`.
  private def leading_line_type(data : Bytes) : String?
    return unless line = first_line(skip_utf8_bom(data))

    TEXT_LEADING_LINES.find_value do |(magic, type)|
      type if line.size == magic.bytesize && match_ignoring_case?(line, magic.to_slice)
    end
  end

  # Returns the mime type of the STL models (the ASCII ones, the binary ones
  # lacking a magic number), told by their leading line (`solid`, and the
  # name, if any), followed by the first facet (or the end of the empty
  # solid), unlike the text (i.e. `solid state`).
  private def stl_type(data : Bytes) : String?
    return unless match_ignoring_case?(data, "solid".to_slice)
    return unless data[5]?.try(&.unsafe_chr.ascii_whitespace?)

    each_line(data) do |line, index|
      next if index == 0
      line = strip_leading_whitespace(line)
      next if line.empty?

      facet = keyword?(line, "facet".to_slice) &&
              keyword?(strip_leading_whitespace(line + "facet".bytesize), "normal".to_slice)
      return ("model/stl" if facet || keyword?(line, "endsolid".to_slice))
    end
  end

  # Whether the *line* starts with the given *keyword* (ignoring its case) as
  # a whole, followed by whitespace, if anything.
  private def keyword?(line : Bytes, keyword : Bytes) : Bool
    match_ignoring_case?(line, keyword) && line[keyword.size]?.try(&.unsafe_chr.ascii_whitespace?) != false
  end

  # Returns the mime type of the WebVTT subtitles, starting with `WEBVTT`,
  # followed by whitespace (i.e. a line terminator), if anything.
  private def webvtt_type(data : Bytes) : String?
    data = skip_utf8_bom(data)

    return unless match?(data, "WEBVTT".to_slice)
    return "text/vtt" unless byte = data[6]?

    "text/vtt" if byte.unsafe_chr.ascii_whitespace?
  end

  # Returns the mime type of the SubRip subtitles, told by their leading cue:
  # its number (1), followed by its timing (i.e. `00:00:01,000 --> ...`).
  private def subrip_type(data : Bytes) : String?
    each_line(skip_utf8_bom(data)) do |line, index|
      if index == 0
        next if line == "1".to_slice
        return
      end
      return unless line.size < 64

      timing = String.new(line)
      return ("application/x-subrip" if timing.ascii_only? && timing.matches?(SRT_TIMING_REGEX))
    end
  end

  # Returns the mime type of the e-mail messages, told by their leading
  # line being one of the `EMAIL_HEADERS`, as well as one of the following
  # ones (up to `EMAIL_HEADER_LINES`).
  private def email_type(data : Bytes) : String?
    each_line(data) do |line, index|
      header = email_header?(line)

      return unless index > 0 || header
      return "message/rfc822" if index > 0 && header
      return if index == EMAIL_HEADER_LINES
    end
  end

  # Whether the given *line* is one of the `EMAIL_HEADERS` (ignoring the
  # case of its name).
  private def email_header?(line : Bytes) : Bool
    return false unless (colon = line.index(':'.ord.to_u8)) && colon < 32

    EMAIL_HEADERS.any? do |name|
      name.size == colon && match_ignoring_case?(line, name)
    end
  end

  # Format of the leading line of the X BitMap images.
  private XBM_REGEX = /\A#define \S+_width \d+\z/

  # Returns the mime type of the mailboxes (mbox), told by the leading line
  # of their first message (`From ` and its sender), followed by one of the
  # `EMAIL_HEADERS`.
  private def mbox_type(data : Bytes) : String?
    return unless match?(data, "From ".to_slice)

    each_line(data) do |line, index|
      return ("application/mbox" if email_header?(line)) if index == 1
    end
  end

  # Returns the mime type of the X BitMap images, told by their leading line
  # (i.e. `#define image_width 16`).
  private def xbm_type(data : Bytes) : String?
    return unless match?(data, "#define ".to_slice) && (line = first_line(data)) && line.size < 256

    line = String.new(line)
    "image/x-bitmap" if line.ascii_only? && line.matches?(XBM_REGEX)
  end

  # Tokens of the PAM header lines, following its magic number in any order.
  private PAM_HEADER_TOKENS = {
    "WIDTH".to_slice, "HEIGHT".to_slice, "DEPTH".to_slice,
    "MAXVAL".to_slice, "TUPLTYPE".to_slice, "ENDHDR".to_slice,
  }

  # Returns the mime type of the Netpbm formats, i.e. `P6\n640 480\n255\n...`,
  # told by their magic number, followed by whitespace, and their width (or
  # a comment), or the tokens of the PAM header, unlike the text (i.e.
  # `P1 plan`).
  private def netpbm_type(data : Bytes) : String?
    return unless data.size > 2 && data[0] == 'P'.ord && data[2].unsafe_chr.ascii_whitespace?
    return unless type = NETPBM_TYPES[digit = data[1].unsafe_chr]?
    # The PAM header ends its magic number with a newline, unlike the
    # (otherwise alike) XV thumbnails, i.e. `P7 332\n`
    return if digit == '7' && data[2] != '\n'.ord

    type if netpbm_header?(strip_leading_whitespace(data + 2), pam: digit == '7')
  end

  # Whether the *header* (following the magic number) starts with a comment,
  # or the width, or one of the `PAM_HEADER_TOKENS` as a whole (followed by
  # whitespace), if *pam*.
  private def netpbm_header?(header : Bytes, *, pam : Bool) : Bool
    return false unless byte = header[0]?
    return true if byte == '#'.ord
    return byte.unsafe_chr.ascii_number? unless pam

    PAM_HEADER_TOKENS.any? do |token|
      match?(header, token) && !!header[token.size]?.try(&.unsafe_chr.ascii_whitespace?)
    end
  end
end
