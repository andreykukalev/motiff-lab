using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Packaged;

namespace MotiffLab.MusicCore.Facade.Packaged;

/// <summary>
/// The calls on packages of pieces (decision record 0051; docs/package-file.md, "The calls"). They stand apart from the facade's
/// own: a package can be gigabytes, so files are named by their paths, read and written in steps by <see cref="PackageFiles"/>,
/// and the musician can stop them. None changes a file of the library: what is to be saved is written into a folder the app
/// gives, and the app puts it in its place once the call has answered, so a call that failed or was stopped changed nothing.
/// They share nothing with the open pieces and may run on a thread of their own.
/// </summary>
public static class PackageCalls
{
    /// <summary>Answers the call <paramref name="name"/>; a failure is an answer too, as in the facade.</summary>
    /// <param name="request">The call's JSON object.</param>
    /// <param name="files">The app's files.</param>
    public static string Call(string name, string? request, PackageFiles files)
    {
        ArgumentNullException.ThrowIfNull(name);
        ArgumentNullException.ThrowIfNull(files);
        try
        {
            using Request fields = Request.Parse(request);
            return name switch
            {
                "package.make" => PackageMaking.Make(fields, files),
                "package.look" => PackageAdding.Look(fields, files),
                "package.add" => PackageAdding.Add(fields, files, IdSource.Random),
                "package.unmark" => PackageAdding.Unmark(fields, files),
                _ => throw new FacadeException("unknownCall", $"There is no call \"{name}\"."),
            };
        }
        catch (PackageException refused)
        {
            return Answer.Write(json =>
            {
                json.WriteString("error", JsonWrite.Name(refused.Failure));
                json.WriteString("message", refused.Message);
                if (refused.App is { } app)
                {
                    json.WriteString("app", app);
                }
            });
        }
        catch (OperationCanceledException)
        {
            return Answer.Error("stopped", "The musician stopped it.");
        }
        catch (FacadeException refused)
        {
            return Answer.Error(refused.Code, refused.Message);
        }
        catch (Exception failed) when (failed is IOException or UnauthorizedAccessException)
        {
            return Answer.Error("files", failed.Message);
        }
        catch (Exception failed) when (failed is ArgumentException or InvalidOperationException or ProjectFileException or FormatException)
        {
            return Answer.Error("badRequest", failed.Message);
        }
    }
}