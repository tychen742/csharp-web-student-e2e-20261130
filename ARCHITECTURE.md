# Architecture

The browser sends HTTP requests to Apache on port 80. Apache proxies to Kestrel on `127.0.0.1:5080`. Razor Pages renders HTML and validates POST forms with antiforgery tokens. EF Core uses SQLite and parameterized queries. `Program.Main` configures the app explicitly.

`GET /` calculates an order total. `GET /health` returns JSON status `ok`. `/inventory` lists products; `/inventory/edit/{id?}` displays or submits an add/edit form; `/inventory/delete/{id}` displays a confirmation and deletes only on POST. Products have a name, quantity, and unit price. Validation constrains names to 80 characters, quantities to 0 to 100000, and prices to 0.01 to 1000000. Invalid forms do not save. There is no login or authorization layer.

The unprivileged `studentweb` systemd service owns persistent SQLite data and data-protection keys at `/var/lib/student-web`. Root owns executable files. A separate `webdeploy` account accepts a single forced deployment command, with no interactive shell or forwarding. A fixed sudo rule allows only the root-owned deployment helper with no arguments. Deploy archives cannot write persistent data or arbitrary server paths.

Actions compiles and tests a self-contained Linux x64 artifact, then sends it over pinned-host-key SSH. Deployments are serialized in Actions and on the server. The deployer validates before stopping the service, takes a SQLite backup, replaces binaries, and checks both health and inventory through Apache. On failure it restores the previous binaries when available, without restoring or deleting the live database. State and schema migration are separate from binary rollout.
