## Prototype (slice 325 v3): the README as data. The Worker makes it (Readme.of_blocks), the browser gets it in the flags.
## Talon's own types, not `Md.Block`: no raw HTML node, each URL is already checked, an image has its size.
ReadmeDoc :: [].{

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

	Doc : { blocks : List(ReadmeDoc.Block), cut : Bool, source : Str }
}
