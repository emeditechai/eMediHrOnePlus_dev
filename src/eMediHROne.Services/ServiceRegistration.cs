using eMediHROne.Services.Admin;
using eMediHROne.Services.Auth;
using eMediHROne.Services.Data;
using eMediHROne.Services.Employees;
using eMediHROne.Shared.Security;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace eMediHROne.Services;

public static class ServiceRegistration
{
    public static IServiceCollection AddHrServices(this IServiceCollection services, IConfiguration configuration)
    {
        var cs = configuration.GetConnectionString("DefaultConnection")
                 ?? throw new InvalidOperationException("ConnectionStrings:DefaultConnection is not configured.");
        services.AddSingleton<IDbConnectionFactory>(new SqlConnectionFactory(cs));
        services.AddMemoryCache();
        services.Configure<ApiAuthOptions>(configuration.GetSection(ApiAuthOptions.SectionName));
        services.Configure<DocumentOptions>(configuration.GetSection(DocumentOptions.SectionName));
        services.AddSingleton<IApiTokenService, ApiTokenService>();
        services.AddSingleton<IPermissionService, PermissionService>();
        services.AddScoped<IAuthService, AuthService>();
        services.AddScoped<IEmployeeService, EmployeeService>();
        services.AddScoped<IDocumentService, DocumentService>();
        services.AddScoped<IAdminService, AdminService>();
        return services;
    }
}
