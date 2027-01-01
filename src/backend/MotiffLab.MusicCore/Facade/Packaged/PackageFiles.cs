namespace MotiffLab.MusicCore.Facade.Packaged;

/// <summary>
/// The app's files as the package calls need them, and the progress they tell: music-core opens no file itself.
/// </summary>
/// <param name="read">Opens the file at a path to be read; it can seek.</param>
/// <param name="write">Opens a new file at a path to be written.</param>
/// <param name="goesOn">
/// Told after each step how many pieces are done and how many bytes of their files were copied in all; false stops the call.
/// Null for a call nobody watches.
/// </param>
public sealed class PackageFiles(Func<string, Stream> read, Func<string, Stream> write, Func<int, long, bool>? goesOn = null)
{
    private int _pieces;
    private long _bytes;

    internal Stream Read(string path) => read(path);

    internal Stream Write(string path) => write(path);

    internal byte[] Bytes(string path)
    {
        using Stream from = read(path);
        using var to = new MemoryStream();
        from.CopyTo(to);
        return to.ToArray();
    }

    internal void Write(string path, byte[] bytes)
    {
        using Stream to = write(path);
        to.Write(bytes);
    }

    /// <summary>Tells the app that more of a file was copied.</summary>
    /// <exception cref="OperationCanceledException">The musician stopped it.</exception>
    internal void Copied(long bytes)
    {
        _bytes += bytes;
        Tell();
    }

    /// <summary>Tells the app that one more piece is done.</summary>
    /// <exception cref="OperationCanceledException">The musician stopped it.</exception>
    internal void PieceDone()
    {
        _pieces++;
        Tell();
    }

    private void Tell()
    {
        if (goesOn?.Invoke(_pieces, _bytes) == false)
        {
            throw new OperationCanceledException();
        }
    }
}