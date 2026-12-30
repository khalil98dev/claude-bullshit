# To-do

A Windows to-do app with accounts, lists, due dates, priorities, search and reminders.

## Open the app

1. Start **Docker Desktop** and wait until it says it is running.
2. Double-click **Open To-do.cmd**.

The first start takes a few minutes. Later starts take a few seconds.

Your tasks are stored in a Docker volume named `todo-app_db-data`, and the database password is in
the `.env` file. Keep both: deleting the volume deletes every task, and the database can't be opened
without the password. Never share `.env`.

## What is in this folder

| Folder or file | What it is |
| --- | --- |
| `app/` | The desktop app (Flutter) |
| `backend/` | The server (.NET 11) and its tests |
| `compose.yaml` | Runs the server and its PostgreSQL database in Docker |
| `start.ps1` | Does the work behind `Open To-do.cmd` |

## For developers

After changing code, run `.\start.ps1 -Rebuild`.

| Task | Command |
| --- | --- |
| Test the server (needs Docker) | `cd backend; dotnet test` |
| Test the app | `cd app; flutter test` |
| Test the whole app in a real window (server must be running) | `cd app; flutter test integration_test/app_test.dart -d windows` |
| Add a database change | `cd backend; dotnet tool restore; dotnet ef migrations add <Name> --project src/Todo.Api -o Data/Migrations` |
| Build for another server | `cd app; flutter build windows --dart-define=API_URL=https://your-server` |

The whole-app test creates an `e2e-…@example.com` account on the server it runs against.

## Before other people use it

- Host the server online behind HTTPS. It currently answers only on this PC, over plain HTTP. Behind
  a proxy, also configure forwarded headers, because the sign-in rate limit counts requests per IP address.
- Connect an email service. Until then there is no "forgot password", and email addresses are not verified.
- Back up the database on a schedule.
