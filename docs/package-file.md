# The package file, version 1

**Status (2027-01-01):** current. music-core writes and reads it and makes its pieces ready for the library (`Projects.Packaged`, `Facade.Packaged`); the app's screens come next. Why it is so: [0051](architecture/adr/0051-packages.md).

A package is one file that carries one piece, several or a playlist to another musician, or the musician's own files to their other iPad.

## The archive

A ZIP archive. The entries' names are fixed and numbered from 1; none comes from a piece or a file, and none is used as a path.

| Entry | What it is |
| --- | --- |
| `mimetype` | First, stored without packing: `application/vnd.motiff-lab.package+zip`. The first 100 bytes of the file tell a package (`PackageArchive.IsPackage`) |
| `files/1`, `files/2`, … | The PDFs, photos and recordings, byte for byte as they were added, stored without packing; each once, however many pieces name it |
| `pieces/1.json`, … | A piece as an ordinary project file ([project-file.md](project-file.md)) with no bytes of its originals |
| `package.json` | The list below, written last |

## The list (`package.json`)

```jsonc
{
  "format": "motiff-lab-package",
  "version": 1,
  "minReader": 1,                 // the oldest version that may read the package
  "pieceVersion": 28,             // the newest version among the project files inside
  "app": "1.39",                  // the app that made it, as it calls itself
  "createdAt": "…",
  "for": "another" | "self",      // another musician, or the musician's own other iPad
  "playlist": "Концерт 22 марта", // only for a playlist; the pieces are in its order
  "signature": "Ирина Смирнова",  // only when marks are in it; one line, checked by nobody
  "pieces": [                     // pieces/1.json is the first
    { "title": "…", "composer": "…", "notes": true, "marks": true, "files": ["<sha256>", …],
      "pageStarts": [0, 7680, …] }   // where each page of its PDF starts in the notes, when it has both
  ],
  "files": [                      // files/1 is the first
    { "sha256": "…", "bytes": 5872025, "kind": "pdf" | "images" | "audio" | "midi" | "musicXml", "name": "Nocturne.pdf" }
  ]
}
```

`title`, `composer`, `notes`, `marks` and `files` are for the window that shows a package before it is added; the piece itself says them again. An original in a piece finds its file by `sha256`.

`format`, `version`, `minReader` and `app` keep their place and meaning in every later version.

## A piece for another musician

Made by `SharedPiece.Of`, which lists what goes. An original that stays home is a removed original of the copy (a tombstone): the notes still say what they were read from, and the same file added there takes its place, with the sender's marks on its pages if marks were sent. Descriptions carry neither the folder a file lay in nor which device holds it. The piece's dates are the package's.

A piece that has no notes goes only with a PDF, photos or a recording of it; when its first PDF or photos stay home and others go, these are the copy's first (`src_pdf`). Bars taken into the notes from a performance go as note corrections, without the performance. A piece saved by a later version of the app does not go.

## For the musician's own iPad

`"for": "self"`: no signature. Pieces are whole, as they are saved online (`Project.ForOnline`), or there are none and only `files`, each finding its piece by its fingerprint.

## Reading

- **Another kind of file** does not start as a package does.
- **A later version**: `minReader` above 1, or `pieceVersion` above this build's project file. `app` tells which version made it.
- **Damaged**: no readable archive (a file cut short has none), a list that cannot be read, a piece or file missing, a file of another size than listed or whose bytes do not match its `sha256`, a list or piece whose bytes do not match the check sum (CRC-32) the archive keeps of it.
- Limits: the list unpacks to 16 MB at most, a piece to 200 MB, a file to the size listed.
- A package's file is good only after it was copied to the end: the app copies it aside and puts it in its place then.

## The calls

`PackageCalls.Call` in music-core, `ml_package` in the native library, `PackageCore` in the app. They are not calls of the facade: a package can take minutes to copy, so files are named by their paths, a call runs on a thread of its own beside the open pieces, tells its progress (pieces done, bytes copied in all) and can be stopped. None changes a file of the library: what is to be saved is written into a `folder` the app gives, and the app puts it in its place once the call has answered.

| Call | Request | Answer |
| --- | --- | --- |
| `package.make` | `to`, `app`, `now`, `for`, `playlist`, `signature`, `marks`, `onlyFiles`, `pieces`: [`file`, `originals` (the ids that go), `paths` (an original kept outside the project file, by its id)] | The list, as `package.look` answers it |
| `package.look` | `file`, `library`: [`id`, `file`, `keys` (a summary's `pieceKeys`), `missing` (the fingerprints of its files that are not on this iPad)] | The list: `app`, `createdAt`, `for`, `playlist`, `signature`, `files`, `pieces`, each with `here`, the id of the library's piece it is; `fills`, the ids of the pieces here the musician's own package has missing files for |
| `package.add` | `file`, `library`, `folder`, `now`, `copies` (pieces that are here are added once more), `leave` (fingerprints of files not to bring) | `playlist`, `pieces` in the package's order, then those filled: [`id`, `new`, `title`, `file` (left out when the piece here does not change), `layer` (the marks that came), `sounds`: [`original`, `file`, `name`]] |
| `package.unmark` | `folder`, `pieces`: [`file`, `layer`] | `files`: the project file without that layer, null where it had none |

Refusals, as `{"error", "message"}`: `notAPackage`, `damaged`, `newer` (with `app`), `stopped`, `files` (a file could not be read or written), `badRequest`, `unknownCall`.