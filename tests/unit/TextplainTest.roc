import lib.Text

TextplainTest :: [].{}

# R-PX6 Q717 (slice 307): `Text.plain` gives the plain form of a canonical path of Windows. Only 2 forms change (decided by the user, 2026-12-10, Q717):
# `\\?\X:...` (a drive letter of any case) becomes `X:...`, and `\\?\UNC\server\...` (`UNC` in any case, a server that is not empty) becomes `\\server\...`.
# Each other text is the same: `\\?\` alone, `\\?\UNC\` alone, `\\?\Volume{guid}\x`, `\\?\GLOBALROOT\x`, the device path `\\.\pipe\x`, `//?/D:/a`, plain and POSIX paths.
# The function has no host argument: only Windows code calls it (Roots on Windows, RealFiles on a Windows host).
expect {
	rows = [
		("the verbatim drive path", Text.plain("\\\\?\\D:\\a\\b"), "D:\\a\\b"),
		("a lower case drive letter", Text.plain("\\\\?\\d:\\a"), "d:\\a"),
		("the drive root", Text.plain("\\\\?\\C:\\"), "C:\\"),
		("a drive with no part after it", Text.plain("\\\\?\\C:"), "C:"),
		("the verbatim UNC path", Text.plain("\\\\?\\UNC\\srv\\sh\\x"), "\\\\srv\\sh\\x"),
		("the verbatim UNC share only", Text.plain("\\\\?\\UNC\\srv\\sh"), "\\\\srv\\sh"),
		("a device path stays", Text.plain("\\\\.\\pipe\\x"), "\\\\.\\pipe\\x"),
		("a plain drive path stays", Text.plain("D:\\a\\b"), "D:\\a\\b"),
		("a plain UNC path stays", Text.plain("\\\\srv\\sh\\x"), "\\\\srv\\sh\\x"),
		("a drive path with `/` stays", Text.plain("C:/u1/AppData/Local"), "C:/u1/AppData/Local"),
		("a POSIX path stays", Text.plain("/home/u/.cache/roc"), "/home/u/.cache/roc"),
		("a relative path stays", Text.plain("a\\b"), "a\\b"),
		("UNC in lower case", Text.plain("\\\\?\\unc\\srv\\sh\\x"), "\\\\srv\\sh\\x"),
		("UNC in mixed case", Text.plain("\\\\?\\Unc\\srv\\sh"), "\\\\srv\\sh"),
		("an upper case drive letter Z", Text.plain("\\\\?\\Z:\\a"), "Z:\\a"),
		("the prefix alone stays", Text.plain("\\\\?\\"), "\\\\?\\"),
		("UNC alone stays", Text.plain("\\\\?\\UNC\\"), "\\\\?\\UNC\\"),
		("UNC with an empty server stays", Text.plain("\\\\?\\UNC\\\\sh"), "\\\\?\\UNC\\\\sh"),
		("a volume GUID path stays", Text.plain("\\\\?\\Volume{1234}\\x"), "\\\\?\\Volume{1234}\\x"),
		("GLOBALROOT stays", Text.plain("\\\\?\\GLOBALROOT\\x"), "\\\\?\\GLOBALROOT\\x"),
		("the forward slash form stays", Text.plain("//?/D:/a"), "//?/D:/a"),
		("a name that only starts like UNC stays", Text.plain("\\\\?\\UNCX\\srv\\sh"), "\\\\?\\UNCX\\srv\\sh"),
		("the empty text stays", Text.plain(""), ""),
		("only the prefix at the start is removed", Text.plain("\\\\?\\D:\\a\\\\?\\b"), "D:\\a\\\\?\\b"),
		("a prefix in the middle stays", Text.plain("D:\\\\?\\a"), "D:\\\\?\\a"),
		("the text is the same when it is applied twice", Text.plain(Text.plain("\\\\?\\UNC\\srv\\sh\\x")), "\\\\srv\\sh\\x"),
		("a verbatim path with a long name", Text.plain("\\\\?\\D:\\a\\b\\c\\d\\e\\f"), "D:\\a\\b\\c\\d\\e\\f"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
