![SearchLight Logo](https://dl.dropboxusercontent.com/s/sy04ofyyi8es388/searchlight-logo.png)

[![Docs](https://img.shields.io/badge/searchlight-docs-greenyellow)](https://genieframework.github.io/SearchLight.jl/stable/)
# Genie / SearchLight
#### SearchLight is the ORM layer of Genie.jl, the high-performance high-productivity Julia web framework.

SearchLight supports SQLite, MySQL/MariaDB, PostgreSQL and Oracle through separate adapter packages
([SearchLightSQLite](https://github.com/GenieFramework/SearchLightSQLite.jl),
[SearchLightMySQL](https://github.com/GenieFramework/SearchLightMySQL.jl),
[SearchLightPostgreSQL](https://github.com/GenieFramework/SearchLightPostgreSQL.jl),
[SearchLightOracle](https://github.com/GenieFramework/SearchLightOracle.jl)). Models, queries and
migrations are written against SearchLight's API, which every adapter implements for its database.

## Documentation

- [Getting started (without Genie)](docs/src/getting_started.md): a runnable script, with its output,
  that connects to SQLite, creates a table with a migration, defines a model, and saves and queries it.
- [API reference](https://genieframework.github.io/SearchLight.jl/stable/), built from the docstrings and
  the `docs/` folder of this repository.
- [SearchLight guides on the Genie site](https://learn.genieframework.com/framework/searchlight.jl/docs),
  which show SearchLight inside a Genie app.

## Using SearchLight without Genie

SearchLight does not depend on Genie. Add it together with the adapter for your database:

```julia
pkg> add SearchLight SearchLightSQLite
```

```julia
using SearchLight, SearchLightSQLite

SearchLight.connect(Dict("adapter" => "SQLite", "database" => "db/books.sqlite"))

# runs db/migrations/2026121200000000_create_table_books.jl, shown in the getting started guide
SearchLight.Migrations.init()
SearchLight.Migrations.last_up()

Base.@kwdef mutable struct Book <: AbstractModel
  id::DbId = DbId()
  title::String = ""
  author::String = ""
  year::Int = 0
end

save!(Book(title = "Dune", author = "Frank Herbert", year = 1965))
save!(Book(title = "Children of Dune", author = "Frank Herbert", year = 1976))
save!(Book(title = "Neuromancer", author = "William Gibson", year = 1984))

[b.title for b in find(Book, author = "Frank Herbert")]
# => ["Dune", "Children of Dune"]

findone(Book, title = "Neuromancer").year
# => 1984

findone(Book, title = "No such book")
# => nothing

[b.title for b in find(Book, SQLWhere(:year, 1970, ">"))]
# => ["Children of Dune", "Neuromancer"]

q = SQLQuery(where = [SQLWhere(:year, 1965, ">=")], order = [SQLOrder(:year, :desc)], limit = 2)
[b.title for b in all(Book, q)]
# => ["Neuromancer", "Children of Dune"]
```

The [getting started guide](docs/src/getting_started.md) walks through each step, including the
migration file and what `add_index` does.
