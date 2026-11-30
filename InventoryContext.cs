using Microsoft.EntityFrameworkCore;
using System.ComponentModel.DataAnnotations;

public class Product
{
    public int Id { get; set; }
    [Required, StringLength(80)]
    public string Name { get; set; } = "";
    [Range(0, 100000)]
    public int Quantity { get; set; }
    [Range(typeof(decimal), "0.01", "1000000")]
    public decimal Price { get; set; }
}

public class InventoryContext(DbContextOptions<InventoryContext> options) : DbContext(options)
{
    public DbSet<Product> Products => Set<Product>();
}
