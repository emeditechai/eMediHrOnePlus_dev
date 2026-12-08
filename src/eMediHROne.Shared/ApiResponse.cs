namespace eMediHROne.Shared;

/// <summary>Envelope of every API response: { success, message, data }, as in ecare360plus.</summary>
public sealed class ApiResponse<T>
{
    public bool Success { get; set; }
    public string? Message { get; set; }
    public T? Data { get; set; }

    public static ApiResponse<T> Ok(T? data, string? message = null) => new() { Success = true, Data = data, Message = message };
    public static ApiResponse<T> Fail(string message) => new() { Success = false, Message = message };
}

public sealed class PagedResult<T>
{
    public IReadOnlyList<T> Items { get; set; } = [];
    public int Total { get; set; }
    public int Page { get; set; }
    public int PageSize { get; set; }
}

/// <summary>Result of a save procedure: the row id, or a refusal the user should read.</summary>
public sealed class SaveResult
{
    public int Id { get; set; }
    public bool Success { get; set; } = true;
    public string? Message { get; set; }
}
