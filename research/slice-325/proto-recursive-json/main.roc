# Probe (slice 325 design v2): do derived JSON codecs and is_eq work on a recursive nominal type?
import Node

main! = |_args| {
	t : List(Node)
	t = [Node.Quote([Node.Para([Node.Text("a"), Node.Quote([Node.Text("b")])])])]
	s = Encoding.Json.to_str(t)
	echo!("${s}\n")
	back : Try(List(Node), _)
	back = Encoding.Json.parse(s)
	match back {
		Ok(b) => echo!(if (b == t) "round trip equal\n" else "round trip differs\n")
		Err(_) => echo!("parse failed\n")
	}
	Ok({})
}
