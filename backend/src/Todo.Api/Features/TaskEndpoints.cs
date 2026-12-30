using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;
using Todo.Api.Data;

namespace Todo.Api.Features;

public sealed record TaskResponse(
    Guid Id,
    Guid? ListId,
    string Title,
    string? Notes,
    TaskPriority Priority,
    DateOnly? DueDate,
    DateTimeOffset? RemindAt,
    DateTimeOffset? CompletedAt,
    DateTimeOffset CreatedAt)
{
    public static TaskResponse From(TaskItem t) =>
        new(t.Id, t.ListId, t.Title, t.Notes, t.Priority, t.DueDate, t.RemindAt, t.CompletedAt, t.CreatedAt);
}

public sealed record SaveTaskRequest(
    [Required, StringLength(TaskItem.TitleMaxLength)] string Title,
    [StringLength(TaskItem.NotesMaxLength)] string? Notes,
    [EnumDataType(typeof(TaskPriority))] TaskPriority Priority,
    Guid? ListId,
    DateOnly? DueDate,
    DateTimeOffset? RemindAt,
    bool IsCompleted);

public static class TaskEndpoints
{
    public static void MapTaskEndpoints(this IEndpointRouteBuilder app)
    {
        var tasks = app.MapGroup("/api/tasks").WithTags("Tasks").RequireAuthorization();
        tasks.MapGet("/", GetAll);
        tasks.MapPost("/", Create);
        tasks.MapPut("/{id:guid}", Update);
        tasks.MapDelete("/{id:guid}", Delete);
    }

    private static async Task<Ok<List<TaskResponse>>> GetAll(ClaimsPrincipal user, AppDbContext db, CancellationToken ct)
    {
        var userId = user.Id();
        var tasks = await db.Tasks.AsNoTracking()
            .Where(t => t.UserId == userId)
            .OrderBy(t => t.CreatedAt)
            .ToListAsync(ct);
        return TypedResults.Ok(tasks.ConvertAll(TaskResponse.From));
    }

    private static async Task<Results<Created<TaskResponse>, ValidationProblem>> Create(
        SaveTaskRequest request, ClaimsPrincipal user, AppDbContext db, TimeProvider clock, CancellationToken ct)
    {
        var userId = user.Id();
        if (!await OwnsList(db, userId, request.ListId, ct))
        {
            return UnknownList();
        }

        var task = new TaskItem { UserId = userId, Title = request.Title, CreatedAt = clock.GetUtcNow() };
        Apply(request, task, clock);
        db.Tasks.Add(task);
        await db.SaveChangesAsync(ct);
        return TypedResults.Created($"/api/tasks/{task.Id}", TaskResponse.From(task));
    }

    private static async Task<Results<Ok<TaskResponse>, NotFound, ValidationProblem>> Update(
        Guid id, SaveTaskRequest request, ClaimsPrincipal user, AppDbContext db, TimeProvider clock, CancellationToken ct)
    {
        var userId = user.Id();
        var task = await db.Tasks.SingleOrDefaultAsync(t => t.Id == id && t.UserId == userId, ct);
        if (task is null)
        {
            return TypedResults.NotFound();
        }

        if (!await OwnsList(db, userId, request.ListId, ct))
        {
            return UnknownList();
        }

        Apply(request, task, clock);
        await db.SaveChangesAsync(ct);
        return TypedResults.Ok(TaskResponse.From(task));
    }

    private static async Task<Results<NoContent, NotFound>> Delete(
        Guid id, ClaimsPrincipal user, AppDbContext db, CancellationToken ct)
    {
        var userId = user.Id();
        var deleted = await db.Tasks.Where(t => t.Id == id && t.UserId == userId).ExecuteDeleteAsync(ct);
        return deleted == 0 ? TypedResults.NotFound() : TypedResults.NoContent();
    }

    private static void Apply(SaveTaskRequest request, TaskItem task, TimeProvider clock)
    {
        task.Title = request.Title.Trim();
        task.Notes = string.IsNullOrWhiteSpace(request.Notes) ? null : request.Notes.Trim();
        task.Priority = request.Priority;
        task.ListId = request.ListId;
        task.DueDate = request.DueDate;
        // PostgreSQL's timestamptz only accepts UTC values.
        task.RemindAt = request.RemindAt?.ToUniversalTime();
        // Keep the original completion time when an already completed task is edited.
        task.CompletedAt = request.IsCompleted ? task.CompletedAt ?? clock.GetUtcNow() : null;
    }

    private static async Task<bool> OwnsList(AppDbContext db, string userId, Guid? listId, CancellationToken ct) =>
        listId is null || await db.Lists.AnyAsync(l => l.Id == listId && l.UserId == userId, ct);

    private static ValidationProblem UnknownList() =>
        TypedResults.ValidationProblem(new Dictionary<string, string[]>
        {
            ["listId"] = ["This list does not exist."],
        });
}
