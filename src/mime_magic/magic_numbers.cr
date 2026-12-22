module MimeMagic
  # Leading bytes (aka magic numbers) of the formats told by them alone, along
  # with their mime types, checked in order (the first match wins), hence the
  # longer (and so the more specific) ones first.
  #
  # NOTE: An `Array` (as is `OFFSET_MAGIC_NUMBERS`), rather than a `Tuple`,
  # the methods of which are expanded for each of its elements, making their
  # object files too large to link on Windows.
  private MAGIC_NUMBERS = [
    # -- Images
    {"GIF87a".to_slice, "image/gif"},
    {"GIF89a".to_slice, "image/gif"},
    # Camera raw formats, the TIFF-based ones (i.e. CR2) checked before
    # the TIFF itself. Others are either told by their tags (NEF, ARW and
    # DNG, see `raw_tiff_type`), or as TIFF (i.e. PEF).
    {"II*\0\x10\0\0\0CR".to_slice, "image/x-canon-cr2"},
    {"II\x1A\0\0\0HEAPCCDR".to_slice, "image/x-canon-crw"},
    {"IIRO".to_slice, "image/x-olympus-orf"},
    {"IIRS".to_slice, "image/x-olympus-orf"},
    {"MMOR".to_slice, "image/x-olympus-orf"},
    # Shared by the Leica RWL, which is the same format
    {"IIU\0".to_slice, "image/x-panasonic-rw2"},
    {"FUJIFILMCCD-RAW ".to_slice, "image/x-fuji-raf"},
    {"\0MRM".to_slice, "image/x-minolta-mrw"},
    {"FOVb".to_slice, "image/x-x3f"},
    {"II*\0".to_slice, "image/tiff"},
    {"MM\0*".to_slice, "image/tiff"},
    # BigTIFF, the 64-bit variant
    {"II+\0".to_slice, "image/tiff"},
    {"MM\0+".to_slice, "image/tiff"},
    {"II\xBC\x01".to_slice, "image/jxr"},
    {"8BPS".to_slice, "image/vnd.adobe.photoshop"},
    {"qoif".to_slice, "image/qoi"},
    {"BPG\xFB".to_slice, "image/bpg"},
    # SketchUp models, by their leading (UTF-16) string
    {Bytes[0xFF, 0xFE, 0xFF, 0x0E] + "SketchUp Model".encode("UTF-16LE"), "application/vnd.sketchup.skp"},
    # Formats of the visual effects and cinema workflows (i.e. OpenEXR,
    # DPX in either byte order, Cineon and Radiance HDR)
    {Bytes[0x76, 0x2F, 0x31, 0x01], "image/x-exr"},
    {"SDPX".to_slice, "image/dpx"},
    {"XPDS".to_slice, "image/dpx"},
    {Bytes[0x80, 0x2A, 0x5F, 0xD7], "image/x-cineon"},
    {"#?RADIANCE\n".to_slice, "image/vnd.radiance"},
    {"#?RGBE\n".to_slice, "image/vnd.radiance"},
    # JPEG 2000 bare codestream (the files being told by `jpeg2000_type`)
    {Bytes[0xFF, 0x4F, 0xFF, 0x51], "image/j2c"},
    # JPEG XL, as a file (signature box) and a bare codestream, and JPEG XS
    {Bytes[0x00, 0x00, 0x00, 0x0C, 0x4A, 0x58, 0x4C, 0x20, 0x0D, 0x0A, 0x87, 0x0A], "image/jxl"},
    {Bytes[0xFF, 0x0A], "image/jxl"},
    {Bytes[0x00, 0x00, 0x00, 0x0C, 0x4A, 0x58, 0x53, 0x20, 0x0D, 0x0A, 0x87, 0x0A], "image/jxs"},
    # MNG animations and JNG images, PNG siblings
    {Bytes[0x8A, 0x4D, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A], "video/x-mng"},
    {Bytes[0x8B, 0x4A, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A], "image/x-jng"},
    {"gimp xcf ".to_slice, "image/x-xcf"},
    {"icns".to_slice, "image/x-icns"},
    {"DDS ".to_slice, "image/vnd.ms-dds"},
    {"AT&TFORM".to_slice, "image/vnd.djvu"},
    {Bytes[0xAB, 0x4B, 0x54, 0x58, 0x20, 0x31, 0x31, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A], "image/ktx"},
    {Bytes[0xAB, 0x4B, 0x54, 0x58, 0x20, 0x32, 0x30, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A], "image/ktx2"},
    {Bytes[0x59, 0xA6, 0x6A, 0x95], "image/x-sun-raster"},
    # WMF, with the Aldus placeable header
    {Bytes[0xD7, 0xCD, 0xC6, 0x9A], "image/wmf"},
    # ...and without it, by its type (in memory), the size of its header (9
    # words) and the version (3.0 and 1.0), the EMF ones being told by their
    # offset magic number
    {Bytes[0x01, 0x00, 0x09, 0x00, 0x00, 0x03], "image/wmf"},
    {Bytes[0x01, 0x00, 0x09, 0x00, 0x00, 0x01], "image/wmf"},
    # FITS, with the mandatory `SIMPLE = T` leading keyword record
    {"SIMPLE  =                    T".to_slice, "image/fits"},
    {"/* XPM */".to_slice, "image/x-xpixmap"},
    # X11 cursors, followed by the size of their header (16)
    {"Xcur\x10\0\0\0".to_slice, "image/x-xcursor"},
    # Xfig drawings, along with their version, unlike the text (i.e. `#FIG 1`)
    {"#FIG 3.2".to_slice, "image/x-xfig"},
    {"#FIG 3.1".to_slice, "image/x-xfig"},
    {"#FIG 3.0".to_slice, "image/x-xfig"},
    {"#FIG 2.1".to_slice, "image/x-xfig"},
    # ASTC compressed textures
    {Bytes[0x13, 0xAB, 0xA1, 0x5C], "image/astc"},
    # AutoCAD DXF (the ASCII one), by its leading `SECTION` group
    {"  0\nSECTION\n".to_slice, "image/vnd.dxf"},
    {"  0\r\nSECTION\r\n".to_slice, "image/vnd.dxf"},
    {"0\nSECTION\n".to_slice, "image/vnd.dxf"},
    {"0\r\nSECTION\r\n".to_slice, "image/vnd.dxf"},

    # -- Video
    # MXF (i.e. of the professional camcorders), by the key of its leading
    # partition pack
    {Bytes[0x06, 0x0E, 0x2B, 0x34, 0x02, 0x05, 0x01, 0x01, 0x0D, 0x01, 0x02, 0x01, 0x01], "application/mxf"},
    # MPEG-1/2 program stream (i.e. of the DVD camcorders) and video
    # elementary stream
    {Bytes[0x00, 0x00, 0x01, 0xBA], "video/mpeg"},
    {Bytes[0x00, 0x00, 0x01, 0xB3], "video/mpeg"},
    # MPEG-4 Visual and VC-1 (advanced profile) elementary streams, by the
    # start code of their sequence header...
    {Bytes[0x00, 0x00, 0x01, 0xB0], "video/mp4v-es"},
    {Bytes[0x00, 0x00, 0x01, 0x0F], "video/vc1"},
    # ...or the video object and video object layer ones, the former being
    # otherwise mistaken for ICO
    {Bytes[0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x20], "video/mp4v-es"},
    # DV (i.e. of the MiniDV camcorders), by its leading DIF header block,
    # followed by the DSF bit (of 525/60 or 625/50), a zero bit, and the
    # reserved ones (being set)
    {Bytes[0x1F, 0x07, 0x00, 0x3F], "video/dv"},
    {Bytes[0x1F, 0x07, 0x00, 0xBF], "video/dv"},
    {"FLV\x01".to_slice, "video/x-flv"},
    # ASF (i.e. WMV and WMA), by the GUID of its header object
    {Bytes[0x30, 0x26, 0xB2, 0x75, 0x8E, 0x66, 0xCF, 0x11, 0xA6, 0xD9, 0x00, 0xAA, 0x00, 0x62, 0xCE, 0x6C], "application/vnd.ms-asf"},
    # VP8, VP9 and AV1 videos in the IVF container
    {"DKIF".to_slice, "video/x-ivf"},
    {".RMF".to_slice, "application/vnd.rn-realmedia"},
    {"FWS".to_slice, "application/vnd.adobe.flash.movie"},
    {"CWS".to_slice, "application/vnd.adobe.flash.movie"},
    {"ZWS".to_slice, "application/vnd.adobe.flash.movie"},

    # -- Audio
    {"fLaC".to_slice, "audio/flac"},
    # AMR, the wideband variant checked first, sharing the prefix
    {"#!AMR-WB\n".to_slice, "audio/amr-wb"},
    {"#!AMR\n".to_slice, "audio/amr"},
    # CAF, of the version 1
    {"caff\0\x01".to_slice, "audio/x-caf"},
    {".snd".to_slice, "audio/basic"},
    {"MThd".to_slice, "audio/midi"},
    # DTS, by the sync word of its core, in either byte order, and packed
    # into 14 bits as well, and DTS-HD, by the sync word of its substream
    {Bytes[0x7F, 0xFE, 0x80, 0x01], "audio/vnd.dts"},
    {Bytes[0xFE, 0x7F, 0x01, 0x80], "audio/vnd.dts"},
    {Bytes[0x1F, 0xFF, 0xE8, 0x00], "audio/vnd.dts"},
    {Bytes[0xFF, 0x1F, 0x00, 0xE8], "audio/vnd.dts"},
    {Bytes[0x64, 0x58, 0x20, 0x25], "audio/vnd.dts.hd"},
    # AAC with the ADIF header (the ADTS streams, and MP3, being told by
    # `mpeg_audio_type`)
    {"ADIF".to_slice, "audio/aac"},
    # DSD audio, as DSF and DSDIFF
    {"DSD ".to_slice, "audio/x-dsf"},
    {"FRM8".to_slice, "audio/x-dff"},
    # Lossless (and the like) audio: Monkey's Audio, WavPack, TTA, and
    # Musepack (SV8 and SV7)
    {"MAC ".to_slice, "audio/x-ape"},
    {"wvpk".to_slice, "audio/x-wavpack"},
    {"TTA1".to_slice, "audio/x-tta"},
    {"MPCK".to_slice, "audio/x-musepack"},
    {"MP+".to_slice, "audio/x-musepack"},
    {".ra\xFD".to_slice, "audio/vnd.rn-realaudio"},
    {"Creative Voice File\x1A".to_slice, "audio/x-voc"},
    # Tracker modules: FastTracker 2 and Impulse Tracker (the Scream Tracker 3
    # and Protracker ones being told by their offset magic numbers)
    {"Extended Module: ".to_slice, "audio/x-xm"},
    {"IMPM".to_slice, "audio/x-it"},
    # Commodore 64 music (SID), of either variant
    {"PSID\0".to_slice, "audio/prs.sid"},
    {"RSID\0".to_slice, "audio/prs.sid"},

    # -- Archives and compressed data
    {Bytes[0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C], "application/x-7z-compressed"},
    # The deflate method (8) being the only one defined
    {Bytes[0x1F, 0x8B, 0x08], "application/gzip"},
    {"BZh".to_slice, "application/x-bzip2"},
    {"BZ3v1".to_slice, "application/vnd.bzip3"},
    # Snappy, in its framing format, by the leading stream identifier
    {"\xFF\x06\0\0sNaPpY".to_slice, "application/x-snappy-framed"},
    # MS-DOS `COMPRESS.EXE` (i.e. `SETUP.EX_`)
    {"SZDD\x88\xF0\x27\x33".to_slice, "application/x-ms-compress-szdd"},
    {Bytes[0xFD, 0x37, 0x7A, 0x58, 0x5A, 0x00], "application/x-xz"},
    {"LZIP".to_slice, "application/x-lzip"},
    {"\x89LZO\0\r\n\x1A\n".to_slice, "application/x-lzop"},
    # lrzip, of the major version 0 (the raw LZMA ones being told by
    # `lzma_type`)
    {"LRZI\0".to_slice, "application/x-lrzip"},
    # RAR 1.5 to 4.x, and 5.0
    {"Rar!\x1A\x07\0".to_slice, "application/vnd.rar"},
    {"Rar!\x1A\x07\x01\0".to_slice, "application/vnd.rar"},
    {"xar!".to_slice, "application/x-xar"},
    # Debian packages, being `ar` archives with the `debian-binary` member
    {"!<arch>\ndebian-binary".to_slice, "application/vnd.debian.binary-package"},
    {"!<arch>\n".to_slice, "application/x-archive"},
    # ...and the thin ones, referring to their members
    {"!<thin>\n".to_slice, "application/x-archive"},
    # RPM packages, and the delta ones
    {Bytes[0xED, 0xAB, 0xEE, 0xDB], "application/x-rpm"},
    {"drpm".to_slice, "application/x-rpm"},
    # Flatpak bundles, and binary patches (bsdiff)
    {"flatpak\0\x01\0\x89\xE5".to_slice, "application/vnd.flatpak"},
    {"BSDIFF40".to_slice, "application/x-bsdiff"},
    {"MSCF\0\0\0\0".to_slice, "application/vnd.ms-cab-compressed"},
    {"ISc(".to_slice, "application/x-installshield"},
    # cpio, in the portable ASCII formats (the binary ones being checked
    # last, being short)
    {"070707".to_slice, "application/x-cpio"},
    {"070701".to_slice, "application/x-cpio"},
    {"070702".to_slice, "application/x-cpio"},
    {"Cr24".to_slice, "application/x-chrome-extension"},
    {"PAR2\0PKT".to_slice, "application/x-par2"},
    # AppleSingle and AppleDouble (i.e. the `._` files of macOS), of the
    # version 2, sharing the mime type
    {Bytes[0x00, 0x05, 0x16, 0x00, 0x00, 0x02, 0x00, 0x00], "application/applefile"},
    {Bytes[0x00, 0x05, 0x16, 0x07, 0x00, 0x02, 0x00, 0x00], "application/applefile"},
    {"(This file must be converted with BinHex".to_slice, "application/mac-binhex40"},
    # ZIM archives (i.e. of the offline Wikipedia)
    {"ZIM\x04".to_slice, "application/x-openzim"},
    {"WARC/1.0".to_slice, "application/warc"},
    {"WARC/1.1".to_slice, "application/warc"},
    # Disk images of the virtual machines: QEMU (QCOW), VMware (VMDK, the
    # sparse extents of the versions 1 to 3) and Hyper-V (VHDX), the
    # VirtualBox ones (VDI) being told by `vdi_type`
    {"QFI\xFB".to_slice, "application/x-qemu-disk"},
    {"KDMV\x01\0\0\0".to_slice, "application/x-vmdk-disk"},
    {"KDMV\x02\0\0\0".to_slice, "application/x-vmdk-disk"},
    {"KDMV\x03\0\0\0".to_slice, "application/x-vmdk-disk"},
    {"vhdxfile".to_slice, "application/x-vhdx-disk"},
    # LUKS encrypted volumes, of the versions 1 and 2
    {"LUKS\xBA\xBE\0\x01".to_slice, "application/x-raw-disk-image"},
    {"LUKS\xBA\xBE\0\x02".to_slice, "application/x-raw-disk-image"},
    # SquashFS, in either byte order
    {"hsqs".to_slice, "application/vnd.squashfs"},
    {"sqsh".to_slice, "application/vnd.squashfs"},
    {"MSWIM\0\0\0".to_slice, "application/x-ms-wim"},
    # Virtual hard disks (VHD), by the cookie of their footer (copied to the
    # start of the dynamic ones)
    {"conectix".to_slice, "application/x-vhd-disk"},
    # Compressed hunks of data (CHD), being disk images of MAME
    {"MComprHD".to_slice, "application/x-mame-chd"},
    {"\x93NUMPY".to_slice, "application/x-numpy-data"},
    {"StuffIt (c)1997".to_slice, "application/x-stuffit"},

    # -- Documents
    {"%PDF-".to_slice, "application/pdf"},
    {"%FDF".to_slice, "application/fdf"},
    # PostScript, and the DOS EPS binary header
    # PostScript Type 1 fonts (the ASCII ones), checked before PostScript
    {"%!PS-AdobeFont-1".to_slice, "application/x-font-type1"},
    {"%!FontType1".to_slice, "application/x-font-type1"},
    {"%!PS".to_slice, "application/postscript"},
    {Bytes[0xC5, 0xD0, 0xD3, 0xC6], "application/postscript"},
    {"{\\rtf".to_slice, "application/rtf"},
    # TNEF (i.e. `winmail.dat`), by its signature (`0x223E9F78`)
    {"\x78\x9F\x3E\x22".to_slice, "application/vnd.ms-tnef"},
    {"ITOLITLS".to_slice, "application/x-ms-reader"},
    # TeX DVI, by its preamble: the version (2), and the numerator of its
    # unit of measurement (25400000), being fixed
    {Bytes[0xF7, 0x02, 0x01, 0x83, 0x92, 0xC0], "application/x-dvi"},
    {"\\input texinfo".to_slice, "text/x-texinfo"},
    # Manual pages, by their leading comment (the latter one listing the
    # preprocessors)
    {".\\\"".to_slice, "text/troff"},
    {"'\\\"".to_slice, "text/troff"},
    # ...or by their title (or date) macro, and the ones referring to others
    {".TH ".to_slice, "text/troff"},
    {".Dd ".to_slice, "text/troff"},
    {".so man".to_slice, "text/troff"},
    # Printer descriptions (PPD)
    {"*PPD-Adobe:".to_slice, "application/vnd.cups-ppd"},
    {"%YAML 1.".to_slice, "application/yaml"},
    # Chess games (PGN), by their leading tag
    {"[Event \"".to_slice, "application/vnd.chess-pgn"},
    # Adobe InDesign documents (and libraries), by the GUID of their master page
    {Bytes[0x06, 0x06, 0xED, 0xF5, 0xD8, 0x1D, 0x46, 0xE5, 0xBD, 0x31, 0xEF, 0xE7, 0xFE, 0x74, 0xB7, 0x1D], "application/x-indesign"},
    {"ITSF\x03\0\0\0\x60\0\0\0".to_slice, "application/vnd.ms-htmlhelp"},
    # OS/2 help, as INF and HLP
    {"HSP\x01\x9B\0".to_slice, "application/x-os2-inf"},
    {"HSP\x10\x9B\0".to_slice, "application/x-os2-hlp"},
    # Windows help (HLP)
    {"?_\x03\0".to_slice, "application/winhlp"},
    {Bytes[0xE4, 0x52, 0x5C, 0x7B, 0x8C, 0xD8, 0xA7, 0x4D, 0xAE, 0xB1, 0x53, 0x78, 0xD0, 0x29, 0x96, 0xD3], "application/onenote"},
    # PEM (and the like) armored data: certificates (chains of them, RFC 8555),
    # PKCS #7 signatures, OpenPGP keys, signatures and messages, and the other
    # PEM ones
    {"-----BEGIN CERTIFICATE-----".to_slice, "application/pem-certificate-chain"},
    {"-----BEGIN CERTIFICATE".to_slice, "application/x-pem-file"},
    {"-----BEGIN RSA PRIVATE".to_slice, "text/x-ssl-private-key"},
    {"-----BEGIN RSA PUBLIC KEY-----".to_slice, "text/x-ssl-public-key"},
    {"-----BEGIN OPENSSH PRIVATE KEY-----".to_slice, "text/x-ssh-private-key"},
    {"-----BEGIN PKCS7".to_slice, "application/pkcs7-signature"},
    {"-----BEGIN PGP PUBLIC KEY BLOCK".to_slice, "application/pgp-keys"},
    {"-----BEGIN PGP PRIVATE KEY BLOCK".to_slice, "application/pgp-keys"},
    {"-----BEGIN PGP SIGNATURE".to_slice, "application/pgp-signature"},
    {"-----BEGIN PGP MESSAGE".to_slice, "application/pgp-encrypted"},
    {"-----BEGIN ".to_slice, "application/x-pem-file"},
    # OpenSSH public keys, by their type followed by the (Base64-encoded) key,
    # led by the length of its type, and PuTTY private ones
    {"ssh-rsa AAAA".to_slice, "text/x-ssh-public-key"},
    {"ssh-dss AAAA".to_slice, "text/x-ssh-public-key"},
    {"ssh-ed25519 AAAA".to_slice, "text/x-ssh-public-key"},
    {"ecdsa-sha2-nistp256 AAAA".to_slice, "text/x-ssh-public-key"},
    {"ecdsa-sha2-nistp384 AAAA".to_slice, "text/x-ssh-public-key"},
    {"ecdsa-sha2-nistp521 AAAA".to_slice, "text/x-ssh-public-key"},
    # ...the ones of the hardware security keys
    {"sk-ssh-ed25519@openssh.com AAAA".to_slice, "text/x-ssh-public-key"},
    {"sk-ecdsa-sha2-nistp256@openssh.com AAAA".to_slice, "text/x-ssh-public-key"},
    {"PuTTY-User-Key-File-".to_slice, "application/x-putty-private-key"},
    # KeePass password databases, of the versions 1 (KDB) and 2 (KDBX)
    {Bytes[0x03, 0xD9, 0xA2, 0x9A, 0x65, 0xFB, 0x4B, 0xB5], "application/x-keepass"},
    {Bytes[0x03, 0xD9, 0xA2, 0x9A, 0x67, 0xFB, 0x4B, 0xB5], "application/x-keepass2"},
    # GEDCOM encoded as UTF-16, in either byte order (with or without the byte
    # order mark), the UTF-8 one being told by its leading line
    {"\xFE\xFF\x000\0 \0H\0E\0A\0D".to_slice, "text/vnd.familysearch.gedcom"},
    {"\xFF\xFE0\0 \0H\0E\0A\0D\0".to_slice, "text/vnd.familysearch.gedcom"},
    {"\x000\0 \0H\0E\0A\0D".to_slice, "text/vnd.familysearch.gedcom"},
    {"0\0 \0H\0E\0A\0D\0".to_slice, "text/vnd.familysearch.gedcom"},

    # Windows registry exports (5.00) encoded as UTF-16, the other ones being
    # told by their leading line
    {Bytes[0xFF, 0xFE] + "Windows Registry Editor Version 5.00\r\n".encode("UTF-16LE"), "text/x-ms-regedit"},

    # -- Data, models and the like
    # SPSS system files (the ZLIB compressed ones too)
    {"$FL2@(#)".to_slice, "application/x-spss-sav"},
    {"$FL3@(#)".to_slice, "application/x-spss-sav"},
    # JMP data tables, in either byte order
    {Bytes[0xFF, 0xFF, 0x00, 0x00, 0x07, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00], "application/x-jmp-data"},
    {Bytes[0x00, 0x00, 0xFF, 0xFF, 0x00, 0x00, 0x00, 0x07, 0x00, 0x00, 0x00, 0x04, 0x00, 0x01, 0x00, 0x01], "application/x-jmp-data"},
    # Autodesk FBX (the binary one), and Draco compressed geometry, of the
    # major versions 1 and 2
    {"Kaydara FBX Binary  \0".to_slice, "application/x-fbx"},
    {"DRACO\x01".to_slice, "application/x-draco"},
    {"DRACO\x02".to_slice, "application/x-draco"},
    # HDF5, and the classic NetCDF (the 64-bit offset one too, the NetCDF-4
    # ones being HDF5)
    {"\x89HDF\r\n\x1A\n".to_slice, "application/x-hdf5"},
    {"CDF\x01".to_slice, "application/x-netcdf"},
    {"CDF\x02".to_slice, "application/x-netcdf"},
    # ...and the 64-bit data one
    {"CDF\x05".to_slice, "application/x-netcdf"},
    # HDF4
    {Bytes[0x0E, 0x03, 0x13, 0x01], "application/x-hdf"},
    # MATLAB data, of the version 5 onward (the 7.3 ones, being HDF5, too)
    {"MATLAB 5.0 MAT-file".to_slice, "application/x-matlab-data"},
    {"MATLAB 7.3 MAT-file".to_slice, "application/x-matlab-data"},
    # Geospatial data: PMTiles (of the version 3) and FlatGeobuf
    {"PMTiles\x03".to_slice, "application/vnd.pmtiles"},
    {"fgb\x03fgb".to_slice, "application/vnd.fgb"},
    # Robotics logs (MCAP), and systemd journals
    {"\x89MCAP0\r\n".to_slice, "application/vnd.mcap"},
    {"LPKSHHRH".to_slice, "application/x-linux-journal"},
    {"BLENDER".to_slice, "application/x-blender"},
    {"PAR1".to_slice, "application/vnd.apache.parquet"},
    {"ARROW1\0\0".to_slice, "application/vnd.apache.arrow.file"},
    # Avro object container files (the ORC ones being told by `orc_type`)
    {"Obj\x01".to_slice, "application/x-avro"},
    # GGUF models, of the versions 1 to 3 (the TFLite ones being told by their
    # offset magic number, and safetensors by `safetensors_type`)
    {"GGUF\x01\0\0\0".to_slice, "application/x-gguf"},
    {"GGUF\x02\0\0\0".to_slice, "application/x-gguf"},
    {"GGUF\x03\0\0\0".to_slice, "application/x-gguf"},
    # CBOR, by its self-described tag
    {Bytes[0xD9, 0xD9, 0xF7], "application/cbor"},
    {"d8:announce".to_slice, "application/x-bittorrent"},
    # ...the trackerless ones, or of many trackers only, by their other leading
    # keys (being sorted)
    {"d13:announce-list".to_slice, "application/x-bittorrent"},
    {"d10:created by".to_slice, "application/x-bittorrent"},
    {"d13:creation date".to_slice, "application/x-bittorrent"},
    {"d4:infod".to_slice, "application/x-bittorrent"},
    # pcap, in either byte order, with the micro- and nanosecond timestamps
    {Bytes[0xA1, 0xB2, 0xC3, 0xD4], "application/vnd.tcpdump.pcap"},
    {Bytes[0xD4, 0xC3, 0xB2, 0xA1], "application/vnd.tcpdump.pcap"},
    {Bytes[0xA1, 0xB2, 0x3C, 0x4D], "application/vnd.tcpdump.pcap"},
    {Bytes[0x4D, 0x3C, 0xB2, 0xA1], "application/vnd.tcpdump.pcap"},
    # Windows event logs (EVTX), and minidumps, by their signature followed
    # by the version (`0xA793`), the pcapng captures being told by
    # `pcapng_type`, and the ESE databases by their offset magic number
    {"ElfFile\0".to_slice, "application/x-ms-evtx"},
    {"MDMP\x93\xA7".to_slice, "application/x-dmp"},
    # Meteorological data
    {"GRIB".to_slice, "application/grib"},
    {"BUFR".to_slice, "application/bufr"},
    # glTF binary, versions 1 and 2
    {"glTF\x02\0\0\0".to_slice, "model/gltf-binary"},
    {"glTF\x01\0\0\0".to_slice, "model/gltf-binary"},
    # STEP (of the CAD software), VRML, USD (the ASCII one) and E57 models
    {"ISO-10303-21;".to_slice, "model/step"},
    {"#VRML V".to_slice, "model/vrml"},
    {"#usda 1.".to_slice, "model/vnd.usda"},
    {"ASTM-E57".to_slice, "model/e57"},

    # -- Executables and the like
    {Bytes[0x00, 0x61, 0x73, 0x6D, 0x01, 0x00, 0x00, 0x00], "application/wasm"},
    # ...the pre-release ones (of the version 13), and the components
    {Bytes[0x00, 0x61, 0x73, 0x6D, 0x0D, 0x00, 0x00, 0x00], "application/wasm"},
    {Bytes[0x00, 0x61, 0x73, 0x6D, 0x0D, 0x00, 0x01, 0x00], "application/wasm"},
    # LLVM bitcode, bare and wrapped
    {"BC\xC0\xDE".to_slice, "application/x-llvm"},
    {Bytes[0xDE, 0xC0, 0x17, 0x0B], "application/x-llvm"},
    {Bytes[0x4C, 0x00, 0x00, 0x00, 0x01, 0x14, 0x02, 0x00], "application/x-ms-shortcut"},
    # macOS aliases (being bookmarks)
    {"book\0\0\0\0mark\0\0\0\0".to_slice, "application/x-apple-alias"},
    # NES ROMs (iNES), and the ones of the Wii U Virtual Console
    {"NES\x1A".to_slice, "application/x-nes-rom"},
    {"NES\0".to_slice, "application/x-nes-rom"},
    # Nintendo 64 ROMs, in either of their byte orders (the Game Boy and Sega
    # ones being told past their leading bytes)
    {Bytes[0x80, 0x37, 0x12, 0x40], "application/x-n64-rom"},
    {Bytes[0x37, 0x80, 0x40, 0x12], "application/x-n64-rom"},
    {Bytes[0x40, 0x12, 0x37, 0x80], "application/x-n64-rom"},
    # Debugging symbols of the MSVC toolchain (PDB)
    {"Microsoft C/C++ MSF 7.00\r\n\x1A".to_slice, "application/x-ms-pdb"},
    # Lua bytecode (the Erlang BEAM one being told by `chunk_type`)
    {"\x1BLua".to_slice, "application/x-lua-bytecode"},
    # Java serialized objects, keystores (JKS, of the versions 1 and 2, and
    # JCEKS) and modules (JMOD, being ZIP archives led by their own magic)
    {"\xAC\xED\0\x05".to_slice, "application/x-java-serialized-object"},
    {"\xFE\xED\xFE\xED\0\0\0\x01".to_slice, "application/x-java-keystore"},
    {"\xFE\xED\xFE\xED\0\0\0\x02".to_slice, "application/x-java-keystore"},
    {"\xCE\xCE\xCE\xCE\0\0\0\x02".to_slice, "application/x-java-jce-keystore"},
    {"JM\x01\0PK\x03\x04".to_slice, "application/x-java-jmod"},
    # gettext message catalogs (MO), in either byte order
    {"\xDE\x12\x04\x95".to_slice, "application/x-gettext-translation"},
    {"\x95\x04\x12\xDE".to_slice, "application/x-gettext-translation"},

    # -- Fonts (TrueType and EOT being told by `font_type`)
    {"wOFF".to_slice, "font/woff"},
    {"wOF2".to_slice, "font/woff2"},
    {"OTTO\0".to_slice, "font/otf"},
    {"ttcf\0\x01\0\0".to_slice, "font/collection"},
    {"ttcf\0\x02\0\0".to_slice, "font/collection"},
    # Bitmap fonts of X11: BDF and PCF
    {"STARTFONT ".to_slice, "application/x-font-bdf"},
    {"\x01fcp".to_slice, "application/x-font-pcf"},

  ]

  # `MAGIC_NUMBERS` grouped by their first byte (keeping their order), so
  # only the ones sharing it with the data are checked.
  private MAGIC_NUMBERS_BY_FIRST_BYTE = MAGIC_NUMBERS.group_by { |(magic, _)| magic[0] }

  # Mime types of the text formats among the `MAGIC_NUMBERS`, the ones which
  # might follow the UTF-8 byte order mark.
  private TEXT_MAGIC_TYPES = MAGIC_NUMBERS.map(&.last).select(&.starts_with?("text/")).to_set.concat({
    "image/vnd.dxf", "image/x-xfig", "image/x-xpixmap",
    "application/mac-binhex40",
    "application/pem-certificate-chain", "application/x-pem-file",
    "application/pkcs7-signature", "application/pgp-encrypted",
    "application/pgp-keys", "application/pgp-signature",
    "application/postscript", "application/rtf", "application/vnd.chess-pgn",
    "application/vnd.cups-ppd", "application/x-font-bdf",
    "application/x-font-type1",
    "application/x-putty-private-key", "application/yaml",
    "model/step", "model/vnd.usda", "model/vrml",
  })

  # The ones of the `MAGIC_NUMBERS_BY_FIRST_BYTE` of the text formats (see
  # `TEXT_MAGIC_TYPES`), except for the ones of their binary variants, or
  # encoded as UTF-16.
  private TEXT_MAGIC_NUMBERS_BY_FIRST_BYTE = MAGIC_NUMBERS
    .select { |(magic, type)| type.in?(TEXT_MAGIC_TYPES) && magic.all?(&.in?(1_u8..0x7F_u8)) }
    .group_by { |(magic, _)| magic[0] }

  # Magic numbers found at a fixed offset (past some other data), along with
  # their mime types.
  private OFFSET_MAGIC_NUMBERS = [
    # Following the 128 bytes long preamble
    {128, "DICM".to_slice, "application/dicom"},
    {60, "BOOKMOBI".to_slice, "application/x-mobipocket-ebook"},
    # MS Access, the legacy (JET) and the current (ACE) databases
    {4, "Standard Jet DB".to_slice, "application/vnd.ms-access"},
    {4, "Standard ACE DB".to_slice, "application/vnd.ms-access"},
    # ICC color profiles, by the profile file signature
    {36, "acsp".to_slice, "application/vnd.iccprofile"},
    {7, "**ACE**".to_slice, "application/x-ace-compressed"},
    # ESE databases (i.e. of Windows Search or Exchange), by their signature
    # (`0x89ABCDEF`) and the format version (`0x620`), following the checksum
    {4, "\xEF\xCD\xAB\x89\x20\x06\0\0".to_slice, "application/x-ms-ese"},
    # TFLite models, by the file identifier of their FlatBuffer
    {4, "TFL3".to_slice, "application/x-tflite"},
    # EMF, by its signature, followed by the version (`0x10000`)
    {40, " EMF\0\0\x01\0".to_slice, "image/emf"},
    # Game Boy Advance and Nintendo DS ROMs, by the leading bytes of the
    # (compressed) logo of Nintendo
    {4, "\x24\xFF\xAE\x51\x69\x9A\xA2\x21".to_slice, "application/x-gba-rom"},
    {192, "\x24\xFF\xAE\x51\x69\x9A\xA2\x21".to_slice, "application/vnd.nintendo.nitro.rom"},
    # Scream Tracker 3 modules, and Protracker (and alike) ones, by their
    # 4 and 6 to 8 channels markers, following the 31 samples and the order
    {44, "SCRM".to_slice, "audio/x-s3m"},
    {1080, "M.K.".to_slice, "audio/x-mod"},
    {1080, "M!K!".to_slice, "audio/x-mod"},
    {1080, "FLT4".to_slice, "audio/x-mod"},
    {1080, "FLT8".to_slice, "audio/x-mod"},
    {1080, "4CHN".to_slice, "audio/x-mod"},
    {1080, "6CHN".to_slice, "audio/x-mod"},
    {1080, "8CHN".to_slice, "audio/x-mod"},
    # ISO 9660 (i.e. of the CDs and DVDs), by its standard identifier (and
    # the version 1) of the primary volume descriptor, following the system
    # area (32 KiB long)
    {32769, "CD001\x01".to_slice, "application/vnd.efi.iso"},
  ]

  # Returns the mime type of the formats told by their (fixed) magic
  # numbers, see `MAGIC_NUMBERS`. Only the ones of the text formats might
  # follow the UTF-8 byte order mark (as saved by some of the Windows software).
  private def magic_number_type(data : Bytes) : String?
    magic_numbers = MAGIC_NUMBERS_BY_FIRST_BYTE
    if match?(data, UTF8_BOM)
      magic_numbers = TEXT_MAGIC_NUMBERS_BY_FIRST_BYTE
      data += UTF8_BOM.size
    end

    return unless first_byte = data[0]?
    return unless candidates = magic_numbers[first_byte]?

    candidates.find_value do |(magic, type)|
      type if match?(data, magic)
    end
  end

  # Returns the mime type of the formats told by their magic numbers found
  # at a fixed offset, see `OFFSET_MAGIC_NUMBERS`.
  private def offset_magic_number_type(data : Bytes) : String?
    OFFSET_MAGIC_NUMBERS.find_value do |(offset, magic, type)|
      type if match?(data, magic, offset)
    end
  end
end
