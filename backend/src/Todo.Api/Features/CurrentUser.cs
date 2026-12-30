using System.Security.Claims;

namespace Todo.Api.Features;

public static class CurrentUser
{
    public static string Id(this ClaimsPrincipal user) =>
        user.FindFirstValue(ClaimTypes.NameIdentifier)
        ?? throw new InvalidOperationException("The endpoint requires a signed-in user.");
}
