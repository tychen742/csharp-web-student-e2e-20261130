using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

public class InventoryEditModel(InventoryContext database) : PageModel
{
    [BindProperty] public Product Product { get; set; } = new();
    public async Task<IActionResult> OnGetAsync(int? id)
    {
        if (id is null) return Page();
        var existing = await database.Products.FindAsync(id.Value);
        if (existing is null) return NotFound();
        Product = existing;
        return Page();
    }
    public async Task<IActionResult> OnPostAsync(int? id)
    {
        if (!ModelState.IsValid) return Page();
        Product target;
        if (id is null) { target = new Product(); database.Products.Add(target); }
        else
        {
            var existing = await database.Products.FindAsync(id.Value);
            if (existing is null) return NotFound();
            target = existing;
        }
        target.Name = Product.Name.Trim();
        target.Quantity = Product.Quantity;
        target.Price = Product.Price;
        await database.SaveChangesAsync();
        return RedirectToPage("Index");
    }
}
