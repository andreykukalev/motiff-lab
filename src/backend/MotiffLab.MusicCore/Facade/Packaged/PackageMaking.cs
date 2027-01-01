using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Packaged;

namespace MotiffLab.MusicCore.Facade.Packaged;

/// <summary>"package.make": the pieces the musician chose written into a package.</summary>
internal static class PackageMaking
{
    /// <summary>
    /// {"to": the package's path, "app", "now", "for" ("another", "self"), "playlist", "signature", "marks", "onlyFiles",
    /// "pieces": [{"file": its project file, "originals": [ids that go], "paths": {id: the path of an original kept outside
    /// the project file}}]} → the package's list, as package.look answers it. The pieces go in the order given.
    /// </summary>
    public static string Make(Request fields, PackageFiles files)
    {
        PackageHeader header = new(fields.Required("app"), fields.Now(), fields.Enum<PackageFor>("for") ?? PackageFor.Another)
        {
            Playlist = fields.Text("playlist"),
            Signature = fields.Text("signature"),
        };
        bool marks = fields.Bool("marks") ?? false, onlyFiles = fields.Bool("onlyFiles") ?? false;
        List<Request> pieces = [.. fields.Elements("pieces").Select(Request.Of)];
        if (pieces.Count == 0)
        {
            throw FacadeException.BadRequest("A package has at least one piece.");
        }

        Request paths = Request.Empty;
        using Stream to = files.Write(fields.Required("to"));
        using var writer = new PackageWriter(to, header, (_, original) => files.Read(paths.Required(original.Id)), files.Copied);
        foreach (Request each in pieces)
        {
            paths = each.Object("paths");
            Project project = ProjectFile.Read(files.Bytes(each.Required("file")));
            HashSet<string> originals = [.. each.Texts("originals")];
            if (onlyFiles)
            {
                writer.AddFiles(project, originals);
            }
            else
            {
                writer.Add(project, originals, marks);
            }

            files.PieceDone();
        }

        PackageManifest manifest = writer.Finish();
        return Answer.Write(json => PackageManifestFile.WriteList(json, manifest));
    }
}