# tds

A Microsoft SQL Server client for [Blood](https://blood-lang.org), written in Blood, without C code.
It speaks TDS, the protocol of SQL Server.

Early development: the API will change. Tested with SQL Server 2025, on macOS with Blood 0.0.25.

**Blood's cryptography and TLS have not been audited, so do not use this for servers that matter.**

## Install

Add this to `package.blood`, then run `blood pkg lock`.

```blood
deps: [
    Dep { name: "tds", source: .Git { url: "https://github.com/k11q/tds.git", tag: "v0.3.0" }, caps: [.Clock, .Fs, .Net, .Random] }
]
```

## Use

```blood
fn print_users(url: str)
    needs { std.sys.Net, std.sys.Dns, std.sys.Poll, std.sys.Clock, std.sys.Random, std.sys.TlsRoots, std.sys.Stdio } fails { tds.Error } {
    let conn = tds.connect(tds.Config.from_url(url)?)?
    defer conn.close()
    let _ = conn.query(tds.with_values("insert into users(name) values (@p1)", [.Some("Ann")]), 0)?
    let users = conn.query("select top 100 id, name from users", 100)?
    for row in users.rows { for value in row { std.sys.Stdio.eprintln(if value is .Text(t) { t.clone() } else { "" }) } }
}
```

An address looks like `sqlserver://user:password@host:1433/database`.

- `Conn.query` runs statements and keeps the rows of the last result.
- `Conn.start` and `Conn.event` give everything a batch does, piece by piece: columns, rows, counts.
- `with_values` puts values into a statement without a way for them to become SQL. `None` is NULL.
- `Conn.cancel` stops a statement, and the connection still works. `Conn.ready` waits a while for
  the next event, so that you can stop in between.
- `connect_over` uses a socket that is already open, such as one to an SSH tunnel.

## Security

- Encryption is on unless the address ends with `?sslmode=disable`, and the server's certificate and
  name are always checked. `connect_with_roots` trusts certificates that you choose.
- **Without encryption, others on the network can read everything, also the password**, because SQL
  Server only hides that a little. Use this only on your own computer or through a tunnel.
- A server that insists on encryption does not get the password without it.

## Limits

- Encryption is only what Microsoft calls *strict* (TDS 8), with TLS 1.3. SQL Server 2025 has it, and
  so should Azure SQL and SQL Server 2022 on Windows, which are not tested. Older servers only work
  without encryption.
- Logs in with a user and password, or with an access token of Microsoft Entra in `Config.token`, which was not tried with Azure yet. Not with
  Windows accounts. Getting the token is up to you.
- Text that is not Unicode is read if it is UTF-8 or Western European (Windows-1252). Letters of
  other alphabets in `varchar` become `�`. `nvarchar` always works.
- `geometry`, `geography` and `hierarchyid` are given as bytes. `vector` is given as text.
- Values up to 256 MB.

## Test

```sh
./check.sh
```

This tests against a real server in Docker when Docker is running, and accepts Microsoft's licence
for the free Developer edition. On a Mac, some versions of Docker cannot run SQL Server 2025. A
[Lima](https://lima-vm.io) machine can:

```sh
limactl start --name=sql --vm-type=vz --rosetta --mount-none --memory=3 template:docker
DOCKER_HOST=unix://$HOME/.lima/sql/sock/docker.sock ./check.sh
```

`testdata/` has certificates that are only for these tests.
