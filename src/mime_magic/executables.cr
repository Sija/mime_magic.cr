module MimeMagic
  # Mime types of the ELF files, by their type (`e_type`).
  private ELF_TYPES = {
    1_u16 => "application/x-object",
    2_u16 => "application/x-executable",
    # Shared by the position-independent executables, telling them apart
    # taking more than the ELF header
    3_u16 => "application/x-sharedlib",
    4_u16 => "application/x-coredump",
  }

  # Leading bytes (magic numbers) of the Mach-O binaries, 32- and 64-bit
  # ones, in either byte order (the fat ones being told by `cafebabe_type`).
  private MACH_O_MAGIC_NUMBERS = {
    Bytes[0xFE, 0xED, 0xFA, 0xCE], Bytes[0xFE, 0xED, 0xFA, 0xCF],
    Bytes[0xCE, 0xFA, 0xED, 0xFE], Bytes[0xCF, 0xFA, 0xED, 0xFE],
  }

  # The offset of the PE header (`e_lfanew`) at most, following the DOS stub
  # (being far shorter, but for the rare dual-mode executables), for it to
  # be guessed as PE, when it lies past the data.
  private MAX_PE_HEADER_OFFSET = 0x10000

  # Returns the mime type of the Windows (PE) and DOS executables (`MZ`),
  # told apart by the offset of the relocation table (`e_lfarlc`), being
  # below 0x40 for the DOS ones, lacking the new header (and its offset,
  # `e_lfanew`), and by the `PE\0\0` signature at that offset otherwise,
  # following the DOS header (and stub). Best guessed as PE, when it lies
  # past the *data*, within `MAX_PE_HEADER_OFFSET`, unlike the text (i.e.
  # `MZ is ...`, read as a far larger offset).
  private def windows_executable_type(data : Bytes) : String?
    return unless match?(data, "MZ".to_slice) && (relocations = uint16_le(data, 0x18))
    return "application/x-dosexec" if relocations < 0x40
    return unless (offset = uint32_le(data, 0x3C)) && offset >= 0x40

    if offset <= data.size - 4
      if match?(data, "PE\0\0".to_slice, offset.to_i)
        "application/vnd.microsoft.portable-executable"
      else
        "application/x-dosexec"
      end
    elsif offset <= MAX_PE_HEADER_OFFSET
      "application/vnd.microsoft.portable-executable"
    end
  end

  # Returns the mime type of the ELF files, told by their type (i.e. an
  # executable or a shared library), read in their byte order (the 6th
  # byte being 1 for little-endian, 2 for big-endian), and of the AppImage
  # ones (of the type 2), told by their magic number, within the padding of
  # the ELF identification.
  private def elf_type(data : Bytes) : String?
    return unless match?(data, "\x7FELF".to_slice)
    return "application/vnd.appimage" if match?(data, "AI\x02".to_slice, 8)

    type =
      case data[5]?
      when 1 then uint16_le(data, 16)
      when 2 then uint16_be(data, 16)
      end
    type.try { |value| ELF_TYPES[value]? } || "application/x-elf"
  end

  # Returns the mime type of the Mach-O binaries, and of the Java classes,
  # the fat (universal) Mach-O ones sharing their magic number (`0xCAFEBABE`),
  # told apart by the number of the architectures (being small) following
  # it, or the (major) version of the class (being at least 45).
  private def cafebabe_type(data : Bytes) : String?
    return "application/x-mach-binary" if data[0, 4]?.in?(MACH_O_MAGIC_NUMBERS)
    return unless match?(data, "\xCA\xFE\xBA\xBE".to_slice) && (value = uint32_be(data, 4))
    return "application/x-mach-binary" if value < 45

    "application/x-java" if (uint16_be(data, 6) || 0) >= 45
  end

  # Leading bytes of the logo of Nintendo, at the offset 260 of the Game Boy
  # ROMs.
  private GAMEBOY_LOGO = Bytes[0xCE, 0xED, 0x66, 0x66, 0xCC, 0x0D, 0x00, 0x0B, 0x03, 0x73, 0x00, 0x83, 0x00, 0x0C, 0x00, 0x0D]

  # Returns the mime type of the Game Boy ROMs, told by the logo of Nintendo,
  # and the Game Boy Color ones among them, by their flag (the highest bit
  # of the byte at the offset 323).
  private def gameboy_type(data : Bytes) : String?
    return unless match?(data, GAMEBOY_LOGO, 260)

    data[323]?.try(&.bit(7)) == 1 ? "application/x-gameboy-color-rom" : "application/x-gameboy-rom"
  end

  # Names of the console within the header of the Sega Mega Drive (aka
  # Genesis) ROMs, preceded by a space in some of them.
  private GENESIS_NAMES = {"SEGA MEGA DRIVE", "SEGA GENESIS", " SEGA MEGA DRIVE", " SEGA GENESIS"}.map(&.to_slice)

  # Returns the mime type of the Sega Mega Drive ROMs, told by the name of the
  # console at the offset 256, and the high byte of the (24-bit) address of
  # their entry point being 0, unlike the text.
  private def genesis_type(data : Bytes) : String?
    return unless data[4]? == 0

    "application/x-genesis-rom" if GENESIS_NAMES.any? { |name| match?(data, name, 256) }
  end

  # Returns the mime type of the compiled Python files, told by the magic
  # number of the Python 3 ones: 2 bytes (the 2nd being `0x0C` to `0x0E`)
  # followed by `\r\n`.
  private def python_bytecode_type(data : Bytes) : String?
    return unless match?(data, "\r\n".to_slice, 2) && data[1].in?(0x0C..0x0E)

    "application/x-bytecode.python"
  end

  # Returns the mime type of the Dalvik executables (DEX), and the optimized
  # ones (ODEX), by their magic number followed by the 3 digits long version
  # (i.e. `dex\n035\0`).
  private def dalvik_executable_type(data : Bytes) : String?
    return unless (version = data[4, 4]?) && version[3] == 0
    return unless version[0, 3].all?(&.unsafe_chr.ascii_number?)

    case data[0, 4]
    when "dex\n".to_slice then "application/vnd.android.dex"
    when "dey\n".to_slice then "application/vnd.android.dey"
    end
  end
end
