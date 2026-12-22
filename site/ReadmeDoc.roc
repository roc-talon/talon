## The README of a package as data (slice 325, `docs/slices/325-readme.md` 4.1). The Worker makes it (`Readme.of_blocks`), the browser gets it in the flags.
## Talon's own types, not `Md.Block`: no raw HTML node, each URL passed S-95 or S-96, an image has its size.
ReadmeDoc :: [].{

	## `level` of a heading is 2 to 6.
	Block := [
		Para(List(ReadmeDoc.Inline)),
		Heading({ level : U8, id : Str, content : List(ReadmeDoc.Inline) }),
		Rule,
		Code({ lang : Str, text : Str }),
		Quote(List(ReadmeDoc.Block)),
		Items({ ordered : Bool, start : U64, tight : Bool, items : List(List(ReadmeDoc.Block)) }),
		Table({ aligns : List([Plain, Left, Center, Right]), head : List(List(ReadmeDoc.Inline)), rows : List(List(List(ReadmeDoc.Inline))) }),
	].{
		is_eq : _
		encoder_for : _
		parser_for : _
	}

	Inline := [
		Text(Str),
		Code(Str),
		Break,
		Emph(List(ReadmeDoc.Inline)),
		Strong(List(ReadmeDoc.Inline)),
		Link({ href : Str, content : List(ReadmeDoc.Inline) }),
		Image({ src : Str, alt : Str, width : Str, height : Str }),
	].{
		is_eq : _
		encoder_for : _
		parser_for : _
	}

	## `source`: the GitHub blob URL of the README.
	Doc : { blocks : List(ReadmeDoc.Block), cut : Bool, prefixed : Bool, source : Str }
}
