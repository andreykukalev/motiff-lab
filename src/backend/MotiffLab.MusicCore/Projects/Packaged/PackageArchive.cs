using System.Buffers.Binary;
using System.Globalization;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// The container of a package (docs/package-file.md), shared by <see cref="PackageWriter"/> and <see cref="PackageReader"/>: a
/// ZIP whose first entry says what it is, the names of its entries and how bytes are copied, counted and fingerprinted. No
/// name of an entry comes from a piece or a file, and none is ever used as a path.
/// </summary>
internal static class PackageArchive
{
    public const string Manifest = "package.json";

    /// <summary>The first entry, stored as it is, so the first bytes of the file tell a package, a half-received one too.</summary>
    public const string MediaTypeEntry = "mimetype";

    public const string MediaType = "application/vnd.motiff-lab.package+zip";

    /// <summary>The most the list of a package, and a piece of it without its files, may unpack to: far above any real one.</summary>
    public const long MostManifest = 16L * 1024 * 1024;

    public const long MostPiece = 200L * 1024 * 1024;

    private const int LocalHeader = 30;

    public static string PieceEntry(int index) => string.Create(CultureInfo.InvariantCulture, $"pieces/{index + 1}.json");

    public static string FileEntry(int index) => string.Create(CultureInfo.InvariantCulture, $"files/{index + 1}");

    /// <summary>Whether a file that starts with <paramref name="start"/> (its first 100 bytes are enough) is a package, whatever it is called.</summary>
    public static bool IsPackage(ReadOnlySpan<byte> start)
    {
        if (start.Length < LocalHeader || !start.StartsWith("PK\u0003\u0004"u8))
        {
            return false;
        }

        int name = BinaryPrimitives.ReadUInt16LittleEndian(start[26..]);
        int extra = BinaryPrimitives.ReadUInt16LittleEndian(start[28..]);
        ReadOnlySpan<byte> rest = start[LocalHeader..];
        return name == MediaTypeEntry.Length && rest.StartsWith(Encoding.ASCII.GetBytes(MediaTypeEntry))
            && rest.Length > name + extra && rest[(name + extra)..].StartsWith(Encoding.ASCII.GetBytes(MediaType));
    }

    /// <summary>
    /// The whole of an entry that fits in memory; damage when it unpacks to more than <paramref name="most"/>, or not to what was
    /// packed: the ZIP reader itself does not check its sums.
    /// </summary>
    public static byte[] Bytes(ZipArchiveEntry entry, long most)
    {
        using Stream from = entry.Open();
        using var to = new MemoryStream();
        Copy(from, to, most, null, CancellationToken.None);
        byte[] bytes = to.ToArray();
        return Crc32(bytes) == entry.Crc32 ? bytes : throw PackageException.Damaged(entry.FullName);
    }

    /// <summary>The check sum a ZIP keeps of each entry (CRC-32, ISO 3309).</summary>
    private static uint Crc32(ReadOnlySpan<byte> bytes)
    {
        uint sum = uint.MaxValue;
        foreach (byte each in bytes)
        {
            sum ^= each;
            for (int bit = 0; bit < 8; bit++)
            {
                sum = (sum >> 1) ^ ((sum & 1) * 0xEDB88320u);
            }
        }

        return ~sum;
    }

    /// <summary>
    /// Copies <paramref name="from"/> to <paramref name="to"/> piece by piece, so a recording of any length never stands in
    /// memory whole, telling <paramref name="copied"/> the bytes of each step; the fingerprint and size of what was copied.
    /// </summary>
    /// <exception cref="PackageException">There are more than <paramref name="most"/> bytes, whatever the entry says of itself.</exception>
    /// <exception cref="OperationCanceledException">The musician stopped it.</exception>
    public static (string Sha256, long Bytes) Copy(Stream from, Stream to, long most, Action<long>? copied, CancellationToken stop)
    {
        using var hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        byte[] buffer = new byte[128 * 1024];
        long total = 0;
        int read;
        while ((read = from.Read(buffer)) > 0)
        {
            stop.ThrowIfCancellationRequested();
            total += read;
            if (total > most)
            {
                throw PackageException.Damaged("size");
            }

            hash.AppendData(buffer, 0, read);
            to.Write(buffer, 0, read);
            copied?.Invoke(read);
        }

        return (Convert.ToHexStringLower(hash.GetHashAndReset()), total);
    }
}