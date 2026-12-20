# gdb script: one line for each group of functions that the lambda-set solver of the Roc compiler visits: the time, the number of occurrences,
# and the source line of the body of each function. It needs a Debug build of the compiler (with symbols). See README.md, "Find the functions".
import gdb, time
gdb.execute("set pagination off")
gdb.execute("set debuginfod enabled off")
out = open(gdb.convenience_variable("out").string(), "w")
start = time.time()
names = {}


def item(guarded, i):
    return guarded["__guarded_backing"]["ptr"][i]


def union_member(v, name):  # a Zig tagged union: the member is in the value or in its payload
    for f in v.type.fields():
        if f.name == name:
            return v[f.name]
    for f in v.type.fields():
        if f.type.strip_typedefs().code in (gdb.TYPE_CODE_STRUCT, gdb.TYPE_CODE_UNION):
            r = union_member(v[f.name], name)
            if r is not None:
                return r
    return None


def text(s):
    return s["ptr"].string(length=int(s["len"]), errors="replace")


def place(lifted, fn):
    body = int(union_member(item(lifted["fns"], fn)["body"], "roc"))
    loc = item(lifted["expr_locs"], body)
    raw = bytes(gdb.selected_inferior().read_memory(int(loc.address), 12))
    f, line = int.from_bytes(raw[0:4], "little"), int.from_bytes(raw[4:8], "little")
    # An absent file is 0: an index is stored plus one.
    return "?" if f == 0 else "%s:%d" % (text(item(lifted["source_files"], f - 1)["qualified_name"]), line)


class Visit(gdb.Breakpoint):
    def stop(self):
        try:
            self.visit()
        except gdb.error:  # gdb.MemoryError is one: the first stop is before the frame is made
            pass
        return False

    def visit(self):
        frame = gdb.newest_frame()
        s, g = frame.read_var("self"), int(frame.read_var("group"))
        n = int(s["group_occs"]["ptr"][g]["items"]["len"])
        if n >= 8:
            program = s["program"]
            groups = program["binding_groups"]
            try:
                ids = [int(groups["fns"]["ptr"][i]) for i in range(int(groups["starts"]["ptr"][g]), int(groups["starts"]["ptr"][g + 1]))]
                where = " ".join(place(program["lifted"], i) for i in ids)
            except (gdb.error, gdb.MemoryError, TypeError) as e:
                where = repr(e)
            out.write("%.1f group %d occurrences %d  %s\n" % (time.time() - start, g, n, where))
            out.flush()


Visit("lambda_solved.instances.Discovery.visitGroup")
gdb.execute("run")
