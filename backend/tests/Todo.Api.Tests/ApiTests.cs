using System.Net;
using System.Net.Http.Json;

namespace Todo.Api.Tests;

public sealed class ApiTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    private sealed record TaskDto(
        Guid Id, Guid? ListId, string Title, string? Notes, string Priority,
        DateOnly? DueDate, DateTimeOffset? RemindAt, DateTimeOffset? CompletedAt);

    private sealed record ListDto(Guid Id, string Name);

    private static object Body(
        string title = "Buy milk", string priority = "Medium", Guid? listId = null,
        string? dueDate = null, string? remindAt = null, bool isCompleted = false) =>
        new { title, priority, listId, dueDate, remindAt, isCompleted };

    private static async Task<T> Send<T>(Task<HttpResponseMessage> request)
    {
        var response = await request;
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<T>())!;
    }

    [Theory]
    [InlineData("/api/tasks")]
    [InlineData("/api/lists")]
    public async Task Requires_sign_in(string url)
    {
        var response = await api.CreateClient().GetAsync(url);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task Rejects_short_password_and_wrong_password()
    {
        var client = api.CreateClient();
        var email = $"{Guid.NewGuid():N}@example.com";

        var weak = await client.PostAsJsonAsync("/api/auth/register", new { email, password = "short" });
        Assert.Equal(HttpStatusCode.BadRequest, weak.StatusCode);

        await client.PostAsJsonAsync("/api/auth/register", new { email, password = ApiFixture.Password });
        var wrong = await client.PostAsJsonAsync("/api/auth/login", new { email, password = "not the password" });
        Assert.Equal(HttpStatusCode.Unauthorized, wrong.StatusCode);
    }

    [Fact]
    public async Task Creates_updates_completes_and_deletes_a_task()
    {
        var client = await api.SignedInClientAsync();
        var created = await Send<TaskDto>(client.PostAsJsonAsync("/api/tasks",
            Body("  Buy milk  ", "High", dueDate: "2027-01-05", remindAt: "2027-01-05T09:00:00+03:00")));

        Assert.Equal("Buy milk", created.Title);
        Assert.Equal("High", created.Priority);
        Assert.Equal(new DateOnly(2027, 1, 5), created.DueDate);
        Assert.Equal(DateTimeOffset.Parse("2027-01-05T06:00:00Z"), created.RemindAt);
        Assert.Null(created.CompletedAt);

        var url = $"/api/tasks/{created.Id}";
        var completed = await Send<TaskDto>(client.PutAsJsonAsync(url, Body(isCompleted: true)));
        Assert.NotNull(completed.CompletedAt);

        await client.PutAsJsonAsync(url, Body("Renamed", isCompleted: true));
        var saved = Assert.Single(await Send<List<TaskDto>>(client.GetAsync("/api/tasks")));
        Assert.Equal("Renamed", saved.Title);
        Assert.Equal(completed.CompletedAt!.Value, saved.CompletedAt!.Value, TimeSpan.FromMilliseconds(1));

        Assert.Null((await Send<TaskDto>(client.PutAsJsonAsync(url, Body()))).CompletedAt);

        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync(url)).StatusCode);
        Assert.Empty(await Send<List<TaskDto>>(client.GetAsync("/api/tasks")));
    }

    [Fact]
    public async Task Rejects_invalid_tasks_and_lists()
    {
        var client = await api.SignedInClientAsync();
        object[] invalid = [Body(""), Body("   "), Body(new string('x', 201)), Body(priority: "Urgent"), Body(listId: Guid.NewGuid())];
        foreach (var body in invalid)
        {
            Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync("/api/tasks", body)).StatusCode);
        }

        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync("/api/lists", new { name = " " })).StatusCode);
    }

    [Fact]
    public async Task Deleting_a_list_keeps_its_tasks()
    {
        var client = await api.SignedInClientAsync();
        var list = await Send<ListDto>(client.PostAsJsonAsync("/api/lists", new { name = "Work" }));
        await Send<ListDto>(client.PutAsJsonAsync($"/api/lists/{list.Id}", new { name = "Office" }));
        Assert.Equal("Office", Assert.Single(await Send<List<ListDto>>(client.GetAsync("/api/lists"))).Name);

        var task = await Send<TaskDto>(client.PostAsJsonAsync("/api/tasks", Body(listId: list.Id)));
        Assert.Equal(list.Id, task.ListId);

        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"/api/lists/{list.Id}")).StatusCode);
        Assert.Null(Assert.Single(await Send<List<TaskDto>>(client.GetAsync("/api/tasks"))).ListId);
    }

    [Fact]
    public async Task Users_cannot_see_or_change_each_others_data()
    {
        var owner = await api.SignedInClientAsync();
        var stranger = await api.SignedInClientAsync();
        var list = await Send<ListDto>(owner.PostAsJsonAsync("/api/lists", new { name = "Private" }));
        var task = await Send<TaskDto>(owner.PostAsJsonAsync("/api/tasks", Body(listId: list.Id)));

        Assert.Empty(await Send<List<TaskDto>>(stranger.GetAsync("/api/tasks")));
        Assert.Empty(await Send<List<ListDto>>(stranger.GetAsync("/api/lists")));

        HttpResponseMessage[] attempts =
        [
            await stranger.PutAsJsonAsync($"/api/tasks/{task.Id}", Body("Hacked")),
            await stranger.DeleteAsync($"/api/tasks/{task.Id}"),
            await stranger.PutAsJsonAsync($"/api/lists/{list.Id}", new { name = "Hacked" }),
            await stranger.DeleteAsync($"/api/lists/{list.Id}"),
        ];
        Assert.All(attempts, r => Assert.Equal(HttpStatusCode.NotFound, r.StatusCode));

        var intoForeignList = await stranger.PostAsJsonAsync("/api/tasks", Body(listId: list.Id));
        Assert.Equal(HttpStatusCode.BadRequest, intoForeignList.StatusCode);
        Assert.Equal("Buy milk", Assert.Single(await Send<List<TaskDto>>(owner.GetAsync("/api/tasks"))).Title);
    }
}
