using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.EntityFrameworkCore;

public class InventoryIndexModel(InventoryContext database) : PageModel
{
    public List<Product> Products { get; private set; } = [];
    public async Task OnGetAsync() => Products = await database.Products.AsNoTracking().OrderBy(p => p.Name).ToListAsync();
}
