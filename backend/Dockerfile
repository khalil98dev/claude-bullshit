FROM mcr.microsoft.com/dotnet/sdk:11.0 AS build
WORKDIR /src
COPY src/Todo.Api/Todo.Api.csproj src/Todo.Api/
RUN dotnet restore src/Todo.Api
COPY src/ src/
RUN dotnet publish src/Todo.Api -c Release --no-restore -o /app

FROM mcr.microsoft.com/dotnet/aspnet:11.0
WORKDIR /app
COPY --from=build /app .
USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "Todo.Api.dll"]
