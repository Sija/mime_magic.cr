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
    "luajit"  => "text/x-lua",
    "awk"     => "text/x-awk",
    "gawk"    => "text/x-awk",
    "mawk"    => "text/x-awk",
    "nawk"    => "text/x-awk",
    "sed"     => "text/x-sed",
    "make"    => "text/x-makefile",
    "pwsh"    => "application/x-powershell",
    "Rscript" => "text/x-r",
    "julia"   => "text/julia",
    "groovy"  => "text/x-groovy",
    "elixir"  => "text/x-elixir",
    "escript" => "text/x-erlang",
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
    # Batch files of MS-DOS and Windows
    {"@echo off", "text/x-msdos-batch"},
  }

  # Mime types of the INI-like formats, by their leading section (ignoring
  # its case): desktop entries, Windows shortcuts to the web pages, systemd
  # units and Flatpak references.
  private INI_SECTIONS = {
    {"[Desktop Entry]", "application/x-desktop"},
    {"[InternetShortcut]", "application/x-mswinurl"},
    # ...led by their properties, by the identifier of the format of these
    {"[{000214A0-0000-0000-C000-000000000046}]", "application/x-mswinurl"},
    {"[Unit]", "text/x-systemd-unit"},
    {"[Flatpak Ref]", "application/vnd.flatpak.ref"},
  }

  # The number of the comments `skip_comments` skips at most.
  private MAX_LEADING_COMMENTS = 100

  # Leading commands of the LaTeX documents.
  private TEX_COMMANDS = {"\\documentclass{", "\\documentclass["}.map(&.to_slice)

  # Format of the SYLK records following the `ID` one, by the fields leading
  # them, matched as a whole, so that the rows of CSV (i.e. `P;Paper`, or
  # `B;X1 Carbon`) aren't mistaken for them.
  private SYLK_RECORD_REGEX = /\A(?:
    B;(?:X\d+;Y\d+ | Y\d+;X\d+) | # Bounds
    # Cell, by its coordinates, or value
    C;(?:[XY]\d+ | K(?:[-+]?[\d.]+(?:[Ee][-+]?\d+)? | ".* | TRUE | FALSE | \#[A-Z\d\/]+[!?]?)) |
    E(?!;) | # End
    # Format, by its coordinates, widths of the columns, or styles
    F;(?:[CMPRXY]\d+ | W\d+\x20\d+\x20\d+ | [DF][A-Z$*%-]\d+[A-Z-]\d* | S[BDILMRST]+\d* | [EGHKN]) |
    NE;[EFS][^;]*;[EFS].* |                     # External link
    NN;N[^;]+;(?:[^;]+;)*E.* |                  # Name, and its expression
    NU;[FL][^;]*;[FL].* |                       # File name substitution
    O;[A-Z]\d*(?:\x20[\d.]+)? |                 # Options
    P;P(?:General | [^A-Za-z1-9;].* | [dmyhs]+[^A-Za-z;].*) | # Number format
    P;[EF][^;]+;(?:[^;]+;)*M\d+ |               # Font
    W;N\d+(?:\x20\d+)*                          # Window
  )(?:;|\z)/x

  # Leading bytes of the diffs: the command (or the file) they're of, or the
  # header of the original file.
  private DIFF_PREFIXES = {"diff -", "Index: ", "--- "}.map(&.to_slice)

  # Leading bytes of the Git diffs, the paths of the special characters being
  # quoted (i.e. `"a/caf\303\251.txt"`).
  private GIT_DIFF_PREFIXES = {"diff --git a/", %(diff --git "a/)}.map(&.to_slice)

  # The number of the lines of the diffs the file headers lie within.
  private DIFF_HEADER_LINES = 16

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
    first_line(skip_utf8_bom(data)).try { |line| line_type(line, TEXT_LEADING_LINES) }
  end

  # Returns the mime type of the INI-like formats, told by their leading
  # section, following the comments, if any, see `INI_SECTIONS`.
  private def ini_type(data : Bytes) : String?
    return unless (data = skip_comments(data, {'#', ';'})) && data[0]? == '['.ord

    first_line(data).try { |line| line_type(line, INI_SECTIONS) }
  end

  # Returns the mime type of the LaTeX documents, told by their leading command,
  # following the comments, if any, see `TEX_COMMANDS`.
  private def tex_type(data : Bytes) : String?
    return unless data = skip_comments(data, {'%'})

    "text/x-tex" if TEX_COMMANDS.any? { |command| match?(data, command) }
  end

  # Returns the *data* past the leading comments (the lines starting with one
  # of the *markers*) and whitespace, or `nil` if there's more than
  # `MAX_LEADING_COMMENTS` of them, or the last one is cut short.
  private def skip_comments(data : Bytes, markers) : Bytes?
    # Once more, for the data following the last one allowed
    (MAX_LEADING_COMMENTS + 1).times do
      data = strip_leading_whitespace(data)
      return data unless data[0]?.try(&.unsafe_chr.in?(markers))
      return unless size = line_size(data)

      data += size + 1
    end
  end

  # Returns the mime type of the given *line* by the *types*, ignoring its case
  # and trailing whitespace.
  private def line_type(line : Bytes, types) : String?
    line = strip_trailing_whitespace(line)

    types.find_value do |(magic, type)|
      type if line.size == magic.bytesize && match_ignoring_case?(line, magic.to_slice)
    end
  end

  # Returns the mime type of the SYLK spreadsheets, told by their leading `ID`
  # record, followed by 2 others (or the `E` one, ending them), unlike the CSV
  # alike (i.e. `ID;Price`), see `SYLK_RECORD_REGEX`.
  private def sylk_type(data : Bytes) : String?
    data = skip_utf8_bom(data)

    return unless match?(data, "ID;P".to_slice)

    # Terminated by `\r` alone, as written on the classic Mac OS
    # (i.e. preceding the first `\n`, if any, other than as `\r\n`)
    size = line_size(data, '\r')
    terminator = size && size + 1 < (line_size(data) || data.size) ? '\r' : '\n'

    each_line(data, terminator) do |line, index|
      next if index == 0

      return unless String.new(line).scrub.matches?(SYLK_RECORD_REGEX)
      return "application/x-sylk" if index == 2 || line == "E".to_slice
    end
  end

  # Returns the mime type of the (unified) diffs, told by the headers of the
  # original and the new file (`---` and `+++`) following each other, preceded
  # by the lines of the tool writing them (i.e. Git or Subversion), if any.
  # The Git ones might lack them (i.e. of the renames).
  private def diff_type(data : Bytes) : String?
    data = skip_utf8_bom(data)

    return unless DIFF_PREFIXES.any? { |prefix| match?(data, prefix) }
    return "text/x-diff" if GIT_DIFF_PREFIXES.any? { |prefix| match?(data, prefix) }

    original = false
    each_line(data) do |line, index|
      return if index == DIFF_HEADER_LINES
      return "text/x-diff" if original && match?(line, "+++ ".to_slice)

      original = match?(line, "--- ".to_slice)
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
