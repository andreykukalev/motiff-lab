using System.Runtime.InteropServices;
using System.Text;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Facade.Packaged;

namespace MotiffLab.NativeCore;

/// <summary>
/// The C functions of the native music-core (include/motifflab_core.h): the facade of decision record 0020 and the
/// calls on packages (0051). Every function takes bytes and returns a UTF-8 JSON string the caller frees with ml_free; no exception crosses
/// the boundary, so a failure comes back as {"error": …, "message": …}. The iPad app calls the facade from one thread at
/// a time (0019), as its open pieces are not shared between threads; a package's call may run beside it on another. Every new id is random (0026 S3, #317), so two
/// devices working offline never make the same one.
/// </summary>
public static unsafe class Exports
{
    private static readonly MusicCoreFacade s_facade = new(MotiffLab.MusicCore.Projects.IdSource.Random);

    [UnmanagedCallersOnly(EntryPoint = "ml_version")]
    public static byte* Version() => Guard(MusicCoreFacade.Version);

    [UnmanagedCallersOnly(EntryPoint = "ml_open")]
    public static byte* Open(byte* fileName, byte* data, int length, byte* request) =>
        Guard(() => s_facade.Open(Text(fileName), Bytes(data, length), OptionalText(request)));

    [UnmanagedCallersOnly(EntryPoint = "ml_call")]
    public static byte* Call(int piece, byte* name, byte* request) =>
        Guard(() => s_facade.Call(piece, Text(name), OptionalText(request)));

    [UnmanagedCallersOnly(EntryPoint = "ml_close")]
    public static int Close(int piece) => s_facade.Close(piece) ? 1 : 0;

    /// <summary>A call on packages; <paramref name="goesOn"/>, when there is one, is told its progress on the same thread and answers 0 to stop it.</summary>
    [UnmanagedCallersOnly(EntryPoint = "ml_package")]
    public static byte* Package(byte* name, byte* request, delegate* unmanaged<void*, int, long, int> goesOn, void* context) =>
        Guard(() => PackageCalls.Call(Text(name), OptionalText(request), new PackageFiles(
            File.OpenRead, File.Create, (pieces, bytes) => goesOn is null || goesOn(context, pieces, bytes) != 0)));

    [UnmanagedCallersOnly(EntryPoint = "ml_free")]
    public static void Free(byte* text) => NativeMemory.Free(text);

    private static byte* Guard(Func<string> call)
    {
        try
        {
            return Utf8(call());
        }
        catch (Exception error)
        {
            // The facade answers its own failures; this is for one it did not expect.
            return Utf8($$"""{"error":"internal","message":"{{System.Text.Json.JsonEncodedText.Encode(error.Message)}}"}""");
        }
    }

    private static string Text(byte* text) => text is null ? string.Empty : Marshal.PtrToStringUTF8((nint)text) ?? string.Empty;

    private static string? OptionalText(byte* text) => text is null ? null : Marshal.PtrToStringUTF8((nint)text);

    private static byte[] Bytes(byte* data, int length) => data is null || length <= 0 ? [] : new ReadOnlySpan<byte>(data, length).ToArray();

    private static byte* Utf8(string text)
    {
        int count = Encoding.UTF8.GetByteCount(text);
        byte* result = (byte*)NativeMemory.Alloc((nuint)count + 1);
        Encoding.UTF8.GetBytes(text, new Span<byte>(result, count));
        result[count] = 0;
        return result;
    }
}