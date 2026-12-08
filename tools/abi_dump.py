#!/usr/bin/env python3
"""Writes gen/cui-abi.json: the authoritative C declarations of CUI's public
headers, read from clang's JSON AST.

    python3 tools/abi_dump.py [-o gen/cui-abi.json] [--check] [--clang CLANG]

gen/cui-api.json (the upstream exporter's catalog) carries the documentation,
categories, pages and option defaults; this model carries the types. The
binding generator joins the two and refuses to generate when they disagree.

The model is target-neutral: types keep their C spelling (`size_t`,
`uint32_t`, `int64_t`, typedef names), never one host's expansion, and no
sizes or offsets are recorded. Fixed array bounds keep both their value and
their source spelling. Only declarations named `cui_*` / `CUI_*` are
recorded. `--check` compares with the existing file instead of writing it.
Needs clang (`CLANG` or `--clang`).
"""
import argparse, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INCLUDE = os.path.join(ROOT, "vendor", "cui", "include")
HEADERS = ["cui.h", "cui_app.h", "cui_render.h"]   # a declaration belongs to the first of these that declares it
SCHEMA = 1


def die(msg):
    sys.stderr.write("abi_dump: " + msg + "\n")
    sys.exit(1)


def spell(t):
    """Canonical spelling: `bool` for `_Bool`, single spaces, `T *` with no space between stars."""
    t = re.sub(r"\b_Bool\b", "bool", t)
    t = re.sub(r"\s+", " ", t).strip()
    t = re.sub(r"\s*\*\s*", "*", t)
    return re.sub(r"(?<=[\w\]])\*", " *", t)


def clang_ast(clang, header):
    # One fixed freestanding target with only clang's own headers (CUI's public headers need just
    # stdarg/stdbool/stddef/stdint): the output is the same on every host, and parameters keep the
    # spelling they were declared with (on x86-64 a `va_list` parameter would decay to a pointer).
    try:
        resource = subprocess.run([clang, "-print-resource-dir"], capture_output=True, text=True, check=True).stdout.strip()
    except (FileNotFoundError, subprocess.CalledProcessError):
        die(f"cannot run {clang!r}; set CLANG or pass --clang")
    cmd = [clang, "--target=wasm32-unknown-unknown", "-ffreestanding", "-nostdinc",
           "-isystem", os.path.join(resource, "include"), "-x", "c", "-std=c99", "-fsyntax-only",
           "-Xclang", "-ast-dump=json", "-I", INCLUDE, os.path.join(INCLUDE, "cui", header)]
    out = subprocess.run(cmd, capture_output=True, text=True)
    if out.returncode != 0:
        die(f"{' '.join(cmd)} failed:\n{out.stderr}")
    return json.loads(out.stdout)


class Files:
    """Clang's JSON names a location's file only when it changes, so follow it in document order."""

    def __init__(self):
        self.cur = None
        self.text = {}

    def see(self, node):
        locs = []
        if "loc" in node:
            locs.append(node["loc"])
        if "range" in node:
            locs += [node["range"].get("begin", {}), node["range"].get("end", {})]
        for loc in locs:
            for part in (loc.get("spellingLoc", {}), loc.get("expansionLoc", {}), loc):
                if "file" in part:
                    self.cur = part["file"]

    def slice(self, begin, end):       # clang's offsets count bytes
        if self.cur not in self.text:
            with open(self.cur, "rb") as f:
                self.text[self.cur] = f.read()
        return self.text[self.cur][begin:end].decode("utf-8")


class Walker:
    def __init__(self):
        self.functions, self.records, self.enums, self.typedefs = {}, {}, {}, {}

    def run(self, clang):
        for header in HEADERS:
            self.header = header
            self.files = Files()
            self.walk(clang_ast(clang, header))

    def walk(self, node):
        self.files.see(node)
        kind, name = node.get("kind"), node.get("name", "")
        if kind == "RecordDecl" and node.get("completeDefinition"):
            if node["id"] not in self.records and os.path.abspath(self.files.cur or "").startswith(INCLUDE + os.sep):
                self.records[node["id"]] = {"tag": node.get("tagUsed", "struct"), "name": name,
                                            "members": self.members(node), "header": self.header}
            return                                  # system records are not CUI's; members() walked CUI's
        if kind == "EnumDecl" and node["id"] not in self.enums:
            consts = self.constants(node)
            if consts and consts[0]["name"].startswith("CUI_"):
                self.enums[node["id"]] = {"name": name, "constants": consts, "header": self.header}
        elif kind == "FunctionDecl" and name.startswith("cui_") and name not in self.functions:
            self.functions[name] = {
                "header": self.header,
                "returns": spell(node["type"]["qualType"].split("(")[0]),
                "params": [{"name": p.get("name", ""), "type": spell(p["type"]["qualType"])}
                           for p in node.get("inner", []) if p.get("kind") == "ParmVarDecl"],
                "variadic": bool(node.get("variadic")),
            }
        elif kind == "TypedefDecl" and name.startswith("cui_") and name not in self.typedefs:
            self.typedefs[name] = {"header": self.header, "qual": node["type"]["qualType"], "target": self.tag_of(node)}
        for child in node.get("inner", []):
            self.walk(child)

    @staticmethod
    def tag_of(typedef):
        stack = list(typedef.get("inner", []))
        while stack:
            n = stack.pop(0)
            for key in ("ownedTagDecl", "decl"):
                d = n.get(key)
                if d and d.get("kind") in ("RecordDecl", "EnumDecl"):
                    return d["id"]
            if n.get("kind") in ("PointerType", "FunctionProtoType", "ConstantArrayType"):
                return None             # a pointer to a struct is not that struct
            stack.extend(n.get("inner", []))
        return None

    def members(self, rec):
        out, nested = [], None
        for m in rec.get("inner", []):
            self.files.see(m)
            kind = m.get("kind")
            if kind == "RecordDecl" and m.get("completeDefinition"):
                nested = {"tag": m.get("tagUsed", "struct"), "members": self.members(m)}
                self.records[m["id"]] = dict(nested, name="", header=self.header)
            elif kind == "FieldDecl":
                name, qual = m.get("name", ""), m["type"]["qualType"]
                if "(unnamed" in qual or "(anonymous" in qual:
                    if nested is None:
                        die(f"member {name}: nested aggregate without its definition")
                    out.append({"name": name, "type": nested["tag"], "members": nested["members"]})
                    nested = None
                    continue
                entry = {"name": name, "type": spell(qual)}
                if re.search(r"\[\d+\]$", qual) and "(*" not in qual:
                    entry["type"] = spell(re.sub(r"(\[\d+\])+$", "", qual))
                    entry["array"] = self.bounds(m, name, qual)
                out.append(entry)
        return out

    def bounds(self, field, name, qual):
        values = [int(v) for v in re.findall(r"\[(\d+)\]", qual)]
        def offset(loc):               # a location inside a macro expansion reports where it was expanded
            loc = loc.get("expansionLoc", loc)
            return loc.get("offset"), loc.get("tokLen", 1)
        start, _ = offset(field.get("loc", {}))
        end, length = offset(field.get("range", {}).get("end", {}))
        if self.files.cur is None or start is None or end is None:
            die(f"array member {name}: no source range")
        src = self.files.slice(start, end + length)
        m = re.search(r"\b" + re.escape(name) + r"\s*((?:\[[^\]]*\]\s*)+)", src)
        if not m:
            die(f"array member {name}: cannot find its bounds in {src!r}")
        spellings = [s.strip() for s in re.findall(r"\[([^\]]*)\]", m.group(1))]
        if len(spellings) != len(values):
            die(f"array member {name}: {len(values)} dimensions in the type, {len(spellings)} in the source")
        return [{"value": v, "spelling": s} for v, s in zip(values, spellings)]

    @staticmethod
    def constants(enum):
        out, nxt = [], 0
        for c in enum.get("inner", []):
            if c.get("kind") != "EnumConstantDecl":
                continue
            value = None
            stack = list(c.get("inner", []))
            while stack and value is None:
                n = stack.pop(0)
                if n.get("kind") in ("ConstantExpr", "IntegerLiteral") and "value" in n:
                    value = int(n["value"])
                stack.extend(n.get("inner", []))
            nxt = nxt if value is None else value
            out.append({"name": c["name"], "value": nxt})
            nxt += 1
        return out


def model(clang):
    w = Walker()
    w.run(clang)
    structs, enums, typedefs, opaque, named_enum_ids = {}, {}, {}, [], set()
    for name, t in w.typedefs.items():
        target = t["target"]
        if target in w.records:
            r = w.records[target]
            structs[name] = {"header": r["header"], "tag": r["tag"], "members": r["members"]}
        elif target in w.enums:
            e = w.enums[target]
            enums[name] = {"header": e["header"], "constants": e["constants"]}
            named_enum_ids.add(target)
        elif target is not None and t["qual"].startswith(("struct ", "union ")):
            opaque.append(name)
        else:
            typedefs[name] = {"header": t["header"], "type": spell(t["qual"])}
    for eid, e in w.enums.items():
        if eid in named_enum_ids:
            continue
        key = e["name"] or "<unnamed " + e["constants"][0]["name"] + ">"
        enums.setdefault(key, {"header": e["header"], "constants": e["constants"]})
    return {
        "schema": SCHEMA,
        "source": "clang JSON AST of vendor/cui/include/cui/{" + ",".join(HEADERS) + "} (-std=c99, freestanding wasm32-unknown-unknown); tools/abi_dump.py",
        "functions": dict(sorted(w.functions.items())),
        "structs": dict(sorted(structs.items())),
        "opaque": sorted(set(opaque)),
        "typedefs": dict(sorted(typedefs.items())),
        "enums": dict(sorted(enums.items())),
    }


def main():
    ap = argparse.ArgumentParser(description="Write gen/cui-abi.json from CUI's public headers.")
    ap.add_argument("-o", "--output", default=os.path.join(ROOT, "gen", "cui-abi.json"))
    ap.add_argument("--check", action="store_true", help="fail if the file differs instead of writing it")
    ap.add_argument("--clang", default=os.environ.get("CLANG", "clang"))
    args = ap.parse_args()
    text = json.dumps(model(args.clang), indent=2) + "\n"
    rel = os.path.relpath(args.output, ROOT)
    if args.check:
        try:
            with open(args.output, encoding="utf-8") as f:
                same = f.read() == text
        except FileNotFoundError:
            die(f"{rel} does not exist")
        if not same:
            die(f"{rel} is stale; run python3 tools/abi_dump.py")
        print(f"abi_dump: {rel} is up to date")
        return
    tmp = args.output + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
    os.replace(tmp, args.output)
    print(f"abi_dump: wrote {rel}")


if __name__ == "__main__":
    main()
