using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;
using Todo.Api.Data;

namespace Todo.Api.Features;

public sealed record ListResponse(Guid Id, string Name);

public sealed record SaveListRequest([Required, StringLength(TaskList.NameMaxLength)] string Name);

public static class ListEndpoints
{
    public static void MapListEndpoints(this IEndpointRouteBuilder app)
    {
        var lists = app.MapGroup("/api/lists").WithTags("Lists").RequireAuthorization();
        lists.MapGet("/", GetAll);
        lists.MapPost("/", Create);
        lists.MapPut("/{id:guid}", Rename);
        lists.MapDelete("/{id:guid}", Delete);
    }

    private static async Task<Ok<List<ListResponse>>> GetAll(ClaimsPrincipal user, AppDbContext db, CancellationToken ct)
    {
        var userId = user.Id();
        return TypedResults.Ok(await db.Lists
            .Where(l => l.UserId == userId)
            .OrderBy(l => l.CreatedAt)
            .Select(l => new ListResponse(l.Id, l.Name))
            .ToListAsync(ct));
    }

    private static async Task<Created<ListResponse>> Create(
        SaveListRequest request, ClaimsPrincipal user, AppDbContext db, TimeProvider clock, CancellationToken ct)
    {
        var list = new TaskList { UserId = user.Id(), Name = request.Name.Trim(), CreatedAt = clock.GetUtcNow() };
        db.Lists.Add(list);
        await db.SaveChangesAsync(ct);
        return TypedResults.Created($"/api/lists/{list.Id}", new ListResponse(list.Id, list.Name));
    }

    private static async Task<Results<Ok<ListResponse>, NotFound>> Rename(
        Guid id, SaveListRequest request, ClaimsPrincipal user, AppDbContext db, CancellationToken ct)
    {
        var userId = user.Id();
        var list = await db.Lists.SingleOrDefaultAsync(l => l.Id == id && l.UserId == userId, ct);
        if (list is null)
        {
            return TypedResults.NotFound();
        }

        list.Name = request.Name.Trim();
        await db.SaveChangesAsync(ct);
        return TypedResults.Ok(new ListResponse(list.Id, list.Name));
    }

    private static async Task<Results<NoContent, NotFound>> Delete(
        Guid id, ClaimsPrincipal user, AppDbContext db, CancellationToken ct)
    {
        var userId = user.Id();
        var deleted = await db.Lists.Where(l => l.Id == id && l.UserId == userId).ExecuteDeleteAsync(ct);
        return deleted == 0 ? TypedResults.NotFound() : TypedResults.NoContent();
    }
}
