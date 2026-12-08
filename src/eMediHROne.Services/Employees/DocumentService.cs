using System.Security.Cryptography;
using eMediHROne.Services.Auth;
using eMediHROne.Services.Data;
using eMediHROne.Shared;
using Microsoft.Extensions.Options;

namespace eMediHROne.Services.Employees;

public sealed class DocumentOptions
{
    public const string SectionName = "Documents";
    /// <summary>Folder for the encrypted files; relative paths are under the API's content root.</summary>
    public string StorePath { get; set; } = "App_Data/documents";
    /// <summary>Base64 of 32 random bytes (AES-256-GCM).</summary>
    public string EncryptionKey { get; set; } = "";
    public int MaxUploadMB { get; set; } = 10;
}

public sealed class DocumentUpload
{
    public int DocumentTypeId { get; set; }
    public string? DocumentNo { get; set; }
    public string? IssuedBy { get; set; }
    public DateTime? IssueDate { get; set; }
    public DateTime? ExpiryDate { get; set; }
}

public sealed class VerifyRequest
{
    public string Status { get; set; } = "";
    public string? Method { get; set; }
    public string? Remarks { get; set; }
}

public sealed class StoredDocument
{
    public int EmployeeDocumentId { get; set; }
    public int EmployeeId { get; set; }
    public string? FileName { get; set; }
    public string? StoredFile { get; set; }
    public string? ContentType { get; set; }
    public int? FileSize { get; set; }
}

public interface IDocumentService
{
    Task<object?> EmployeeDocumentsAsync(UserContext u, int employeeId);
    Task<SaveResult> UploadAsync(UserContext u, int employeeId, DocumentUpload meta, Stream? file, string? fileName, string? contentType, long length);
    Task<SaveResult> VerifyAsync(UserContext u, int documentId, VerifyRequest r);
    Task<(StoredDocument Doc, byte[] Content)?> OpenAsync(UserContext u, int documentId);
    Task<IReadOnlyList<dynamic>> QueueAsync(UserContext u, string mode, int? branchId, int days);
}

/// <summary>
/// Employee documents (SRS 3A). Files are kept outside the web root, encrypted with AES-256-GCM
/// (file = nonce 12 + tag 16 + ciphertext), named by a random id; the database holds the original name.
/// </summary>
public sealed class DocumentService(IDbConnectionFactory db, IOptions<DocumentOptions> options, IStorePathResolver paths) : IDocumentService
{
    private static readonly HashSet<string> AllowedTypes = new(StringComparer.OrdinalIgnoreCase)
        { ".pdf", ".jpg", ".jpeg", ".png", ".webp" };

    public async Task<object?> EmployeeDocumentsAsync(UserContext u, int employeeId)
    {
        var s = await db.SetsAsync("dbo.usp_Hr_Employee_Documents", new { u.CompanyId, u.UserId, EmployeeId = employeeId });
        if (s.Count == 0) return null;
        return new { checklist = s[0], documents = s.ElementAtOrDefault(1) ?? [], history = s.ElementAtOrDefault(2) ?? [] };
    }

    public async Task<SaveResult> UploadAsync(UserContext u, int employeeId, DocumentUpload meta, Stream? file, string? fileName, string? contentType, long length)
    {
        string? stored = null;
        if (file is not null && length > 0)
        {
            var ext = Path.GetExtension(fileName ?? "");
            if (!AllowedTypes.Contains(ext))
                return new SaveResult { Success = false, Message = "Upload a PDF, JPG, PNG or WEBP file." };
            if (length > options.Value.MaxUploadMB * 1024L * 1024L)
                return new SaveResult { Success = false, Message = $"The file is larger than {options.Value.MaxUploadMB} MB." };

            using var ms = new MemoryStream();
            await file.CopyToAsync(ms);
            var plain = ms.ToArray();
            if (!LooksLike(ext, plain))
                return new SaveResult { Success = false, Message = "The file content does not match its type." };

            stored = $"{DateTime.UtcNow:yyyyMM}/{Guid.NewGuid():N}.bin";
            var full = Path.Combine(paths.Root, stored);
            Directory.CreateDirectory(Path.GetDirectoryName(full)!);
            await File.WriteAllBytesAsync(full, Encrypt(plain));
        }

        var result = await db.SaveAsync("dbo.usp_Hr_EmployeeDocument_Add", new
        {
            u.CompanyId, u.UserId, EmployeeId = employeeId, meta.DocumentTypeId, meta.DocumentNo, meta.IssuedBy,
            IssueDate = meta.IssueDate?.Date, ExpiryDate = meta.ExpiryDate?.Date,
            FileName = file is null ? null : Path.GetFileName(fileName), StoredFile = stored, ContentType = contentType,
            FileSize = file is null ? (int?)null : (int)length
        });
        if (!result.Success && stored is not null) File.Delete(Path.Combine(paths.Root, stored));
        return result;
    }

    public Task<SaveResult> VerifyAsync(UserContext u, int documentId, VerifyRequest r) =>
        db.SaveAsync("dbo.usp_Hr_EmployeeDocument_Verify", new
        {
            u.CompanyId, u.UserId, EmployeeDocumentId = documentId, r.Status,
            Method = string.IsNullOrWhiteSpace(r.Method) ? null : r.Method, r.Remarks
        });

    public async Task<(StoredDocument Doc, byte[] Content)?> OpenAsync(UserContext u, int documentId)
    {
        var doc = await db.RowAsync<StoredDocument>("dbo.usp_Hr_EmployeeDocument_Get", new { u.CompanyId, u.UserId, EmployeeDocumentId = documentId });
        if (doc?.StoredFile is null) return null;
        var full = Path.GetFullPath(Path.Combine(paths.Root, doc.StoredFile));
        if (!full.StartsWith(Path.GetFullPath(paths.Root), StringComparison.Ordinal) || !File.Exists(full)) return null;
        return (doc, Decrypt(await File.ReadAllBytesAsync(full)));
    }

    public Task<IReadOnlyList<dynamic>> QueueAsync(UserContext u, string mode, int? branchId, int days) =>
        db.RowsAsync("dbo.usp_Hr_Document_Queue", new { u.CompanyId, u.UserId, Mode = mode, BranchId = branchId, Days = days });

    private byte[] Key()
    {
        var key = Convert.FromBase64String(options.Value.EncryptionKey);
        if (key.Length != 32) throw new InvalidOperationException("Documents:EncryptionKey must be base64 of 32 bytes.");
        return key;
    }

    private byte[] Encrypt(byte[] plain)
    {
        var nonce = RandomNumberGenerator.GetBytes(12);
        var tag = new byte[16];
        var cipher = new byte[plain.Length];
        using (var aes = new AesGcm(Key(), 16)) aes.Encrypt(nonce, plain, cipher, tag);
        return [.. nonce, .. tag, .. cipher];
    }

    private byte[] Decrypt(byte[] data)
    {
        var plain = new byte[data.Length - 28];
        using (var aes = new AesGcm(Key(), 16)) aes.Decrypt(data[..12], data[28..], data[12..28], plain);
        return plain;
    }

    private static bool LooksLike(string ext, byte[] b) => ext.ToLowerInvariant() switch
    {
        ".pdf" => b.Length > 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46,
        ".png" => b.Length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47,
        ".jpg" or ".jpeg" => b.Length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF,
        ".webp" => b.Length > 12 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50,
        _ => false
    };
}

public interface IStorePathResolver
{
    string Root { get; }
}
