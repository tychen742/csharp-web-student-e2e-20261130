using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.DataProtection;
using System.Globalization;
using System.Net;

public class Program
{
    public static void Main(string[] args)
    {
        var builder = WebApplication.CreateBuilder(args);
        builder.Services.AddRazorPages();
        string dataPath = builder.Configuration["DataPath"] ?? Path.Combine(builder.Environment.ContentRootPath, "data");
        Directory.CreateDirectory(dataPath);
        builder.Services.AddDataProtection().PersistKeysToFileSystem(new DirectoryInfo(Path.Combine(dataPath, "keys")));
        builder.Services.AddDbContext<InventoryContext>(options =>
            options.UseSqlite($"Data Source={Path.Combine(dataPath, "inventory.db")}"));
        var app = builder.Build();
        using (var scope = app.Services.CreateScope())
        {
            var database = scope.ServiceProvider.GetRequiredService<InventoryContext>();
            bool created = database.Database.EnsureCreated();
            if (created)
            {
                database.Products.AddRange(
                    new Product { Name = "Workshop kit", Quantity = 24, Price = 12.50m },
                    new Product { Name = "Safety glasses", Quantity = 40, Price = 8.95m });
                database.SaveChanges();
            }
        }
        string pathBase = builder.Configuration["PathBase"] ?? "";
        if (pathBase.Length > 0)
            app.Use((context, next) => { context.Request.PathBase = pathBase; return next(context); });
        app.UseExceptionHandler(error => error.Run(async context =>
        {
            context.Response.StatusCode = 500;
            await context.Response.WriteAsync("The request could not be completed.");
        }));
        app.MapRazorPages();
        app.MapGet("/health", () => Results.Ok(new { status = "ok" }));
        app.MapGet("/", (HttpRequest request) =>
        {
            string result = "Enter a quantity to calculate an order total.";
            if (request.Query.ContainsKey("quantity"))
            {
                result = int.TryParse(request.Query["quantity"], out int quantity)
                    && quantity >= 1 && quantity <= 1000
                    ? $"Order total: {(quantity * 12.50m).ToString("C", CultureInfo.GetCultureInfo("en-US"))}"
                    : "Enter a whole number from 1 to 1000.";
            }
            return Results.Content($$"""
                <!doctype html><html lang="en"><head><meta charset="utf-8">
                <meta name="viewport" content="width=device-width,initial-scale=1">
                <title>Ridgeline Supply order calculator</title>
                <style>body{font:18px system-ui;margin:8vh auto;padding:24px;max-width:640px;color:#183442;background:#f6f8fa}main{background:white;padding:32px;border-radius:12px}label,input,button{display:block;margin:16px 0}input,button{font:inherit;padding:10px}button{background:#155e75;color:white;border:0;border-radius:6px}output{display:block;padding:16px;background:#edf5f7}</style></head>
                <body><main><p>Ridgeline Supply</p><h1>Order calculator</h1>
                <p><a href="inventory">Open inventory management</a></p><p>Workshop kits cost $12.50 each.</p>
                <form method="get"><label for="quantity">Number of kits</label>
                <input id="quantity" name="quantity" type="number" min="1" max="1000" value="1" required>
                <button type="submit">Calculate total</button></form>
                <output>{{WebUtility.HtmlEncode(result)}}</output>
                <p>Powered by C# and ASP.NET Core.</p></main></body></html>
                """, "text/html");
        });
        app.Run();
    }
}
