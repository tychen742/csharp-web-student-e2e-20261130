using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

public class InventoryDeleteModel(InventoryContext database) : PageModel
{
    public Product Product { get; private set; } = new();
    public async Task<IActionResult> OnGetAsync(int id)
    {
        var existing = await database.Products.FindAsync(id);
        if (existing is null) return NotFound();
        Product = existing;
        return Page();
    }
    public async Task<IActionResult> OnPostAsync(int id)
    {
        var existing = await database.Products.FindAsync(id);
        if (existing is null) return NotFound();
        database.Products.Remove(existing);
        await database.SaveChangesAsync();
        return RedirectToPage("Index");
    }
}
