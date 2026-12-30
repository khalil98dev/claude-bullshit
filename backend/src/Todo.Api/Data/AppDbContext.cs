using Microsoft.AspNetCore.DataProtection.EntityFrameworkCore;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;

namespace Todo.Api.Data;

public sealed class AppDbContext(DbContextOptions<AppDbContext> options)
    : IdentityDbContext<AppUser>(options), IDataProtectionKeyContext
{
    public DbSet<TaskItem> Tasks => Set<TaskItem>();
    public DbSet<TaskList> Lists => Set<TaskList>();

    // Keys that protect sign-in tokens. Stored here so restarts don't sign everyone out.
    public DbSet<DataProtectionKey> DataProtectionKeys => Set<DataProtectionKey>();

    protected override void OnModelCreating(ModelBuilder builder)
    {
        base.OnModelCreating(builder);

        builder.Entity<TaskList>(list =>
        {
            list.Property(l => l.Name).HasMaxLength(TaskList.NameMaxLength);
            list.HasIndex(l => l.UserId);
            list.HasOne<AppUser>().WithMany().HasForeignKey(l => l.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        builder.Entity<TaskItem>(task =>
        {
            task.Property(t => t.Title).HasMaxLength(TaskItem.TitleMaxLength);
            task.Property(t => t.Notes).HasMaxLength(TaskItem.NotesMaxLength);
            task.Property(t => t.Priority).HasConversion<string>().HasMaxLength(10);
            task.HasIndex(t => t.UserId);
            task.HasOne<AppUser>().WithMany().HasForeignKey(t => t.UserId).OnDelete(DeleteBehavior.Cascade);
            // Deleting a list keeps its tasks: they move back to the inbox.
            task.HasOne<TaskList>().WithMany().HasForeignKey(t => t.ListId).OnDelete(DeleteBehavior.SetNull);
        });
    }
}
