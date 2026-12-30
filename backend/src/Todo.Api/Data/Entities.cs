using Microsoft.AspNetCore.Identity;

namespace Todo.Api.Data;

public sealed class AppUser : IdentityUser;

public enum TaskPriority
{
    Low,
    Medium,
    High,
}

public sealed class TaskList
{
    public const int NameMaxLength = 60;

    public Guid Id { get; init; } = Guid.CreateVersion7();
    public required string UserId { get; init; }
    public required string Name { get; set; }
    public DateTimeOffset CreatedAt { get; init; }
}

public sealed class TaskItem
{
    public const int TitleMaxLength = 200;
    public const int NotesMaxLength = 4000;

    public Guid Id { get; init; } = Guid.CreateVersion7();
    public required string UserId { get; init; }

    /// <summary>The list the task belongs to; null means it sits in the inbox.</summary>
    public Guid? ListId { get; set; }
    public required string Title { get; set; }
    public string? Notes { get; set; }
    public TaskPriority Priority { get; set; }

    /// <summary>A calendar day, not a moment, so it never shifts between time zones.</summary>
    public DateOnly? DueDate { get; set; }
    public DateTimeOffset? RemindAt { get; set; }
    public DateTimeOffset? CompletedAt { get; set; }
    public DateTimeOffset CreatedAt { get; init; }
}
