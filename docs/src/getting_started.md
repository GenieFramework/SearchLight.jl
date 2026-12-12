# Getting started (without Genie)

SearchLight is the ORM layer of the Genie framework, but it does not depend on Genie:
`Genie` is not in SearchLight's `Project.toml`, and everything on this page runs as a plain
Julia script.

The code below is one script, split into steps. It was run top to bottom with SearchLight
v2.13.0 and SearchLightSQLite v2.2.2, and the output shown after `# =>` or in the output blocks
is what that run printed.

## Install

SearchLight itself is database agnostic. A separate adapter package talks to the database, and
you load the adapter next to SearchLight:

| Database        | Adapter package                                                                   |
|-----------------|-----------------------------------------------------------------------------------|
| SQLite          | [SearchLightSQLite](https://github.com/GenieFramework/SearchLightSQLite.jl)         |
| PostgreSQL      | [SearchLightPostgreSQL](https://github.com/GenieFramework/SearchLightPostgreSQL.jl) |
| MySQL / MariaDB | [SearchLightMySQL](https://github.com/GenieFramework/SearchLightMySQL.jl)           |
| Oracle          | [SearchLightOracle](https://github.com/GenieFramework/SearchLightOracle.jl)         |

```julia
pkg> add SearchLight SearchLightSQLite
```

The models, `find`, `SQLQuery` and the migration functions used on this page are defined in
SearchLight; each adapter implements the same set of functions (`connect`, `query`,
`to_find_sql`, `Migrations.create_table`, `Migrations.add_index`, ...) for its database, so the
code you write against SearchLight stays the same when you change the adapter. Only SQLite was
run for this page. Whatever you pass as raw SQL (to `SearchLight.query` or inside a
`SQLWhereExpression`) is sent to the database as it is, so that part is in your database's own
dialect.

## Connect

```julia
using SearchLight, SearchLightSQLite

SearchLight.connect(Dict("adapter" => "SQLite", "database" => "db/books.sqlite"))
```

The SQLite adapter creates the file, and the `db/` folder, if they do not exist.

Instead of a `Dict` you can keep the settings in `db/connection.yml`, with one section per
environment. `SearchLight.Configuration.load()` reads that file and `SearchLight.connect()` uses
what was loaded:

```yaml
env: dev

dev:
  adapter: SQLite
  database: db/books.sqlite
```

```julia
SearchLight.Configuration.load()
# => Dict{String, Any}("database" => "db/books.sqlite", "options" => Dict{String, String}(), "adapter" => "SQLite")
SearchLight.connect()
```

## Create the table with a migration

A migration is a Julia module with an `up` function that changes the database schema and a
`down` function that undoes the change. Migrations live in `db/migrations/`, and the digits at
the start of the file name give the order in which they run. Save this as
`db/migrations/2026121200000000_create_table_books.jl`:

```julia
module CreateTableBooks

import SearchLight.Migrations: create_table, column, primary_key, add_index, drop_table

function up()
  create_table(:books) do
    [
      primary_key()
      column(:title, :string, limit = 100)
      column(:author, :string, limit = 100)
      column(:year, :integer)
    ]
  end

  add_index(:books, :author)
  add_index(:books, :title, unique = true)
end

function down()
  drop_table(:books)
end

end
```

`SearchLight.Migrations.new_table("create_table_books", "books")` writes a skeleton of such a
file, with a timestamp in its name, for you to fill in.

Back in the script, run the migration:

```julia
SearchLight.Migrations.init()     # creates the schema_migrations bookkeeping table
SearchLight.Migrations.last_up()  # runs up() of the newest migration that is still down
```

SearchLight logs the SQL it executes, which shows what the migration did:

```
[ Info: CREATE TABLE books (id INTEGER PRIMARY KEY , title TEXT  , author TEXT  , year INTEGER  )
[ Info: CREATE  INDEX books__idx_author ON books (author)
[ Info: CREATE UNIQUE INDEX books__idx_title ON books (title)
[ Info: INSERT INTO schema_migrations VALUES ('2026121200000000')
[ Info: Executed migration CreateTableBooks up
```

### What `add_index` does

`add_index(:books, :author)` creates a database index on the `author` column of the `books`
table: the `CREATE INDEX` statement in the log above. An index is a lookup structure that the
database keeps next to the table. It adds no column and does not change what queries return;
it lets the database find the rows matching a value of the indexed column without reading the
whole table. With `unique = true` the index also makes the database reject a second row with
the same value.

You can ask SQLite how it runs a query. Filtering on the indexed `author` column uses the index,
filtering on `year`, which has no index, reads every row:

```julia
SearchLight.query("EXPLAIN QUERY PLAN SELECT * FROM books WHERE author = 'Frank Herbert'").detail
# => ["SEARCH books USING INDEX books__idx_author (author=?)"]
SearchLight.query("EXPLAIN QUERY PLAN SELECT * FROM books WHERE year = 1965").detail
# => ["SCAN books"]
```

Indexes are not free: the database has to update every index of a table on each insert, update
and delete, and they take up space. Index the columns you filter, join or sort on often, and
the ones that must be unique, rather than every column.

## Define a model

A model is a mutable struct that subtypes `AbstractModel`. Here it is defined with `Base.@kwdef`,
so it has a keyword constructor with a default for every field, and it has an `id::DbId` field
for the primary key. By convention `Book` is stored in the `books` table and each field maps to
the column with the same name.

```julia
Base.@kwdef mutable struct Book <: AbstractModel
  id::DbId = DbId()
  title::String = ""
  author::String = ""
  year::Int = 0
end
```

## Save

`save!` stores the object and returns it as read back from the database, with its `id` set. It
throws if the row cannot be stored.

```julia
dune = save!(Book(title = "Dune", author = "Frank Herbert", year = 1965))
dune.id
# => 1

for (title, author, year) in [("Children of Dune", "Frank Herbert", 1976),
                              ("Neuromancer", "William Gibson", 1984),
                              ("Solaris", "Stanisław Lem", 1961)]
  save!(Book(title = title, author = author, year = year))
end
```

`save` stores the object too, but returns `true` or `false` instead of throwing, and leaves the
object you passed in untouched, so its `id` stays empty:

```julia
draft = Book(title = "Count Zero", author = "William Gibson", year = 1986)
ispersisted(draft)
# => false
save(draft)
# => true
draft.id
# => NULL

count(Book)
# => 5
```

The unique index on `title` from the migration is enforced by the database:

```julia
save!(Book(title = "Dune", author = "Somebody Else", year = 2000))
# throws SQLite.SQLiteException("UNIQUE constraint failed: books.title")
```

## Read: `all`, `find`, `findone`

`all` and `find` return a `Vector` of models. `findone` returns one model, or `nothing` when no
row matches. The examples print titles through this helper to keep the output short:

```julia
titles(books) = [b.title for b in books]

titles(all(Book))
# => ["Dune", "Children of Dune", "Neuromancer", "Solaris", "Count Zero"]
```

Keyword arguments are equality filters on columns, combined with `AND`:

```julia
titles(find(Book, author = "Frank Herbert"))
# => ["Dune", "Children of Dune"]
titles(find(Book, author = "Frank Herbert", year = 1976))
# => ["Children of Dune"]

solaris = findone(Book, title = "Solaris")
# => Book(author::String=Stanisław Lem,id::DbId=4,year::Int64=1961,title::String=Solaris)
findone(Book, title = "No such book")
# => nothing
findone(Book, id = 1).title
# => "Dune"

first(Book).title, last(Book).title
# => ("Dune", "Count Zero")
```

### Conditions other than equality: `SQLWhere` and `SQLWhereExpression`

`SQLWhere(column, value, operator)` is a single condition; the operator defaults to `=`.
`SQLWhereExpression` takes a SQL fragment with `?` placeholders, which are replaced by the
quoted values.

```julia
titles(find(Book, SQLWhere(:year, 1980, ">")))
# => ["Neuromancer", "Count Zero"]

titles(find(Book, SQLWhereExpression("year BETWEEN ? AND ?", 1960, 1970), order = SQLOrder(:year, :desc)))
# => ["Dune", "Solaris"]

titles(find(Book, SQLWhereExpression("title LIKE ?", "%Dune%")))
# => ["Dune", "Children of Dune"]
```

Several conditions go in a `SQLWhereEntity[...]` vector and are joined with `AND`:

```julia
titles(find(Book, SQLWhereEntity[SQLWhere(:author, "Frank Herbert"), SQLWhere(:year, 1970, "<")]))
# => ["Dune"]
```

### Full queries: `SQLQuery`

`SQLQuery` bundles `columns`, `where`, `order`, `limit`, `offset`, `group` and `having`. Pass
it to `all` or `find`. `SearchLight.sql` returns the SQL a query produces without running it.

```julia
q = SQLQuery(where = [SQLWhere(:year, 1965, ">=")], order = [SQLOrder(:year, :desc)], limit = 2)

titles(all(Book, q))
# => ["Count Zero", "Neuromancer"]

SearchLight.sql(Book, q)
# => SELECT "books"."id" AS "books_id", "books"."title" AS "books_title", "books"."author" AS "books_author", "books"."year" AS "books_year" FROM "books" WHERE ("year" >= 1965) ORDER BY books.year DESC LIMIT 2
```

`SearchLight.QueryBuilder` builds the same queries from parts joined with `+`:

```julia
using SearchLight.QueryBuilder

titles(find(Book, where("year > ?", 1970) + order(:title) + limit(2)))
# => ["Children of Dune", "Count Zero"]
```

### Raw SQL and DataFrames

`SearchLight.query` runs any SQL string and returns a `DataFrame`. `SearchLight.DataFrame(Book)`
returns the rows of a model's table as a `DataFrame` instead of a vector of models.

```julia
SearchLight.query("SELECT author, COUNT(*) AS n FROM books GROUP BY author ORDER BY n DESC, author")
```

```
3×2 DataFrame
 Row │ author          n
     │ String          Int64
─────┼───────────────────────
   1 │ Frank Herbert       2
   2 │ William Gibson      2
   3 │ Stanisław Lem       1
```

```julia
SearchLight.DataFrame(Book)
```

```
5×4 DataFrame
 Row │ books_id  books_title       books_author    books_year
     │ Int64     String            String          Int64
─────┼────────────────────────────────────────────────────────
   1 │        1  Dune              Frank Herbert         1965
   2 │        2  Children of Dune  Frank Herbert         1976
   3 │        3  Neuromancer       William Gibson        1984
   4 │        4  Solaris           Stanisław Lem         1961
   5 │        5  Count Zero        William Gibson        1986
```

## Delete and clean up

```julia
delete(solaris)
count(Book)
# => 4

SearchLight.Migrations.last_down()  # runs down() of the newest migration that is up: drops the table
SearchLight.disconnect()
```

## Where to go next

- The API pages in the menu list the docstrings of each module.
- The [SearchLight guides on the Genie site](https://learn.genieframework.com/framework/searchlight.jl/docs)
  show SearchLight used inside a Genie app.
