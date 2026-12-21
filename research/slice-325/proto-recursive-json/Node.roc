## A recursive nominal type, as a Markdown tree is.
Node := [Text(Str), Para(List(Node)), Quote(List(Node))].{
	encoder_for : _
	parser_for : _
	is_eq : _
}
