# Domain refactor metrics

The six folders below share Xcode targets. These are estimates of source dependencies across folders, comparing `a91db75` with `87c5bf8`. All platforms are included.

| Folder | Types before → after | Incoming Ca | Outgoing Ce | A before → after | I before → after | D before → after |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Core | 32 → 32 | 212 → 216 | 12 → 12 | 0 → 0 | .054 → .053 | .946 → .947 |
| Data | 6 → 6 | 65 → 64 | 45 → 45 | 0 → 0 | .409 → .413 | .591 → .587 |
| Domain | 63 → 61 | 378 → 376 | 7 → 11 | 0 → 0 | .018 → .028 | .982 → .972 |
| Features/Artwork | 22 → 23 | 59 → 59 | 25 → 25 | 0 → 0 | .298 → .298 | .702 → .702 |
| Features/Home | 18 → 18 | 17 → 17 | 85 → 84 | 0 → 0 | .833 → .832 | .167 → .168 |
| Features/Library | 67 → 67 | 158 → 158 | 145 → 143 | 0 → 0 | .479 → .475 | .521 → .525 |

## How to read the estimates

- **Abstractness** `A = protocols / types`. Count top-level protocols, classes, actors, structs and enums. Exclude nested types, extensions and type aliases. All six folders have zero top-level protocols. Closures used for dependency injection do not contribute to A.
- **Instability** `I = Ce / (Ca + Ce)`. Count one link per source file and referenced type name owned by another folder. The source gains one outgoing link and the owner gains one incoming link. Count repeated uses in the same file once.
- **Distance from the main sequence** `D = |A + I − 1|`. Values use unrounded inputs. With A at zero, D decreases as instability rises. A lower D alone would be a misleading success criterion here.

The scan included production Swift files under `Packages`, `Apps` and `Extensions`. Each top-level package folder and each feature is a unit. Apps and Extensions are two separate units. Match capitalized identifiers after removing comments and string literals. Ignore file-private declarations and names owned by multiple units for links. SDK and vendor imports are tracked separately. Inferred types and extension calls can go uncounted, and a name match can overcount a reference.

## What changed

- **Domain and Core** remain heavily reused. Extracting `Playlist` and `SearchSongItem` from `Song.swift` counts `ArtworkURLBuilder` and `ArtworkImageVariant` in two more files each. That accounts for all four extra outgoing Domain links and incoming Core links. Domain still references the same four external types, including the iOS fallback art provider.
- **Data and Library** share search decoding. Home, Data and Library share placeholder classification. Home's snapshot store no longer names the API client. Library no longer names either response decoder directly. Other references to the client remain.
- **Artwork** owns the new image cache adapter. Core exchanges byte counts and completion callbacks with it. The number of internal links stayed flat while both `SDWebImageSwiftUI` imports disappeared. Across the six folders, direct `SwiftUI` imports fell from nine to four. Those four are in Artwork. Direct `SDWebImage` imports rose from three to four, all in Artwork.

## Suggested targets

Keep I below .15 for Core and Domain and around .20–.50 for reusable service and feature code. Home coordinates many services. Keep that orchestration local and judge new reusable logic separately. For service boundaries with interchangeable implementations, aim for moderate A (roughly .15–.35) when extracting them. Keep concrete data models simple. Prioritize removing unnecessary outward dependencies over creating protocols to change a score.

<details>
<summary>Reproduce the table with Python 3 and Git</summary>

Run this from the repository root with both revisions available. Each row shows the revision, folder, type count, Ca, Ce, A, I and D.

```python
import collections, re, subprocess

def unit(path):
    parts = path.split("/")
    if parts[0] != "Packages":
        return parts[0]
    return "/".join(parts[1:3]) if parts[1] == "Features" else parts[1]

declaration = r"^((?:(?:@\w+|public|internal|private|fileprivate|final|indirect|nonisolated|open|package) +)*)(class|struct|actor|enum|protocol) +(\w+)"
ignore = r'/\*.*?\*/|//[^\n]*|""".*?"""|"(?:\\.|[^"\\])*"'
for revision in ["a91db75", "87c5bf8"]:
    owners, references = collections.defaultdict(set), []
    types, protocols, incoming, outgoing = (collections.Counter() for _ in range(4))
    roots = ["Packages", "Apps", "Extensions"]
    paths = subprocess.check_output(["git", "ls-tree", "-r", "--name-only", revision, *roots], text=True)
    with subprocess.Popen(["git", "cat-file", "--batch"], stdin=subprocess.PIPE, stdout=subprocess.PIPE) as blobs:
        for path in paths.splitlines():
            if not path.endswith(".swift"):
                continue
            blobs.stdin.write(f"{revision}:{path}\n".encode())
            blobs.stdin.flush()
            size = int(blobs.stdout.readline().split()[-1])
            code = re.sub(ignore, " ", blobs.stdout.read(size + 1).decode(), flags=re.S)
            source = unit(path)
            references.append((source, set(re.findall(r"\b[A-Z]\w*\b", code))))
            for modifiers, kind, name in re.findall(declaration, code, re.M):
                types[source] += 1
                protocols[source] += kind == "protocol"
                if "private" not in modifiers:
                    owners[name].add(source)
    for source, names in references:
        for name in names:
            if len(owners[name]) == 1 and source not in owners[name]:
                outgoing[source] += 1
                incoming[next(iter(owners[name]))] += 1
    for name in ["Core", "Data", "Domain", "Features/Artwork", "Features/Home", "Features/Library"]:
        ca, ce = incoming[name], outgoing[name]
        a, i = protocols[name] / types[name], ce / (ca + ce)
        print(revision, name, types[name], ca, ce, f"{a:.3f} {i:.3f} {abs(a+i-1):.3f}")
```

</details>
