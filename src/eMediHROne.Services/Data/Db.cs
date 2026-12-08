using System.Data;
using Dapper;
using eMediHROne.Shared;
using Microsoft.Data.SqlClient;

namespace eMediHROne.Services.Data;

public interface IDbConnectionFactory
{
    SqlConnection Create();
}

public sealed class SqlConnectionFactory(string connectionString) : IDbConnectionFactory
{
    public SqlConnection Create() => new(connectionString);
}

/// <summary>Stored-procedure helpers: every call is one usp_* (as in ecare360plus EMR.Api services).</summary>
public static class Sp
{
    public static async Task<IReadOnlyList<dynamic>> RowsAsync(this IDbConnectionFactory db, string proc, object? args = null)
    {
        await using var con = db.Create();
        return (await con.QueryAsync(proc, args, commandType: CommandType.StoredProcedure)).ToList();
    }

    public static async Task<IReadOnlyList<T>> RowsAsync<T>(this IDbConnectionFactory db, string proc, object? args = null)
    {
        await using var con = db.Create();
        return (await con.QueryAsync<T>(proc, args, commandType: CommandType.StoredProcedure)).ToList();
    }

    public static async Task<T?> RowAsync<T>(this IDbConnectionFactory db, string proc, object? args = null)
    {
        await using var con = db.Create();
        return await con.QueryFirstOrDefaultAsync<T>(proc, args, commandType: CommandType.StoredProcedure);
    }

    /// <summary>Procedures that save return one row: Id, Success, Message.</summary>
    public static async Task<SaveResult> SaveAsync(this IDbConnectionFactory db, string proc, object args)
    {
        await using var con = db.Create();
        return await con.QueryFirstOrDefaultAsync<SaveResult>(proc, args, commandType: CommandType.StoredProcedure)
               ?? new SaveResult { Success = false, Message = "No result from the database." };
    }

    /// <summary>Every result set as a list of rows, in order.</summary>
    public static async Task<List<List<dynamic>>> SetsAsync(this IDbConnectionFactory db, string proc, object? args = null)
    {
        await using var con = db.Create();
        await using var grid = await con.QueryMultipleAsync(proc, args, commandType: CommandType.StoredProcedure);
        var sets = new List<List<dynamic>>();
        while (!grid.IsConsumed) sets.Add((await grid.ReadAsync()).ToList());
        return sets;
    }
}
