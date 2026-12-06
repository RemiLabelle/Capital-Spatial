"""Duplicated C# methods, ranked by dryer's own score (dryer does not read C#).

    py -3.12 tools/dry.py [--threshold 0.8] <folder or file>...      (run from unit-tests/)

Each method or constructor body becomes a normalized tree the way dryer shapes other languages: brackets and
statements nest, keywords and operators stay, names become :name and literals :literal. Dryer's own code then
fingerprints every subtree and pairs methods by Jaccard similarity (dryer.shape, dryer.scan). The dryer sources
are found in $UB_TOOLS_DIR/dryer/src, else ~/.ub-tools/dryer/src. Exits 2 when a pair scores at the threshold or above.
"""
import argparse
import os
import pathlib
import re
import sys

DRYER = pathlib.Path(os.environ.get("UB_TOOLS_DIR", pathlib.Path.home() / ".ub-tools")) / "dryer" / "src"
sys.path.insert(0, str(DRYER))
from dryer.model import Entry  # noqa: E402
from dryer.scan import find_duplicates  # noqa: E402
from dryer.shape import K, fingerprints, node_count  # noqa: E402

MIN_LINES, MIN_NODES = 4, 20  # dryer's defaults

KEYWORDS = set("""abstract as base bool break case catch char class const continue default do double else enum event
false float for foreach get if in init int internal is new null out override private protected public readonly
record ref return sealed set static string struct switch this throw true try using var void when where while with
yield""".split())

TOKEN = re.compile(r"""
    (?P<skip>//[^\n]*|/\*.*?\*/|\s+)
  | (?P<literal>\$?@?"(?:[^"\\]|\\.|"")*"|'(?:[^'\\]|\\.)*'|\d[\d_]*(?:\.\d+)?[fdmFDM]?)
  | (?P<word>[A-Za-z_]\w*)
  | (?P<op>=>|\?\?=?|\?\.|[-+*/%&|^!=<>]=|&&|\|\||<<|>>|\+\+|--|[{}()\[\];,.:?<>=+\-*/%&|^!~])
""", re.VERBOSE | re.DOTALL)

OPEN = {"{": "}", "(": ")", "[": "]"}


def tokens(source: str):
    """(text, kind, line) for each token, comments and spaces dropped."""
    line = 1
    for match in TOKEN.finditer(source):
        text, kind = match.group(), match.lastgroup
        if kind != "skip":
            yield text, kind, line
        line += text.count("\n")


def atom(text: str, kind: str):
    if kind == "literal":
        return K("literal")
    if kind == "word":
        return K(text) if text in KEYWORDS else K("name")
    return K(text)


def nest(toks: list, start: int):
    """The bracket group opening at toks[start]: a list, statements split on ';' inside braces. Returns (tree, end)."""
    close = OPEN[toks[start][0]]
    group, statement, i = [K(toks[start][0])], [], start + 1
    while toks[i][0] != close:
        if toks[i][0] in OPEN:
            child, i = nest(toks, i)
            statement.append(child)
        elif toks[i][0] == ";" and close == "}":
            group.append(statement + [K(";")])
            statement = []
        else:
            statement.append(atom(toks[i][0], toks[i][1]))
        i += 1
    return group + ([statement] if statement else []), i


def bodies(toks: list):
    """Method, constructor and accessor bodies: a brace group right after ')', or after get/set/init.
    Bodies nested in another body (lambdas, local functions) stay inside it, as dryer does."""
    i = 0
    while i < len(toks):
        if toks[i][0] == "{" and i > 0 and toks[i - 1][0] in (")", "get", "set", "init"):
            tree, end = nest(toks, i)
            yield toks[i][2], toks[end][2], tree
            i = end
        i += 1


def entries(path: pathlib.Path):
    toks = list(tokens(path.read_text(encoding="utf-8")))
    for start, end, tree in bodies(toks):
        if end - start + 1 >= MIN_LINES and node_count(tree) >= MIN_NODES:
            yield Entry("csharp", str(path), start, end, node_count(tree), fingerprints(tree))


def sources(paths):
    for path in map(pathlib.Path, paths):
        files = [path] if path.is_file() else sorted(path.rglob("*.cs"))
        yield from (f for f in files if not {"obj", "bin"} & set(f.parts))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--threshold", type=float, default=0.8)
    parser.add_argument("paths", nargs="+")
    args = parser.parse_args()
    found = [entry for source in sources(args.paths) for entry in entries(source)]
    pairs = find_duplicates(found, args.threshold)
    for pair in pairs:
        print(f"{pair.score:.2f}  {pair.left.file}:{pair.left.start_line}-{pair.left.end_line}"
              f"  ~  {pair.right.file}:{pair.right.start_line}-{pair.right.end_line}")
    print(f"{len(found)} methods, {len(pairs)} pairs at {args.threshold} or above")
    return 2 if pairs else 0


if __name__ == "__main__":
    sys.exit(main())
