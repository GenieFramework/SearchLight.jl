"""
Provides functionality for working with database migrations.
"""
module Migration

import Millboard, Dates, Logging, DataFrames
using Inflector
using SearchLight
import Base.showerror


mutable struct DatabaseMigration # todo: rename the "migration_" prefix for the fields
  migration_hash::String
  migration_file_name::String
  migration_module_name::String
end


struct IrreversibleMigrationException <: Exception
  migration_name::Symbol
  IrreversibleMigrationException(migration_name) = new(Symbol(migration_name))
end

Base.showerror(io::IO, e::IrreversibleMigrationException) = print(io, "Migration $(e.migration_name) is not reversible")


struct ExistingMigrationException <: Exception
  migration_name::Union{Symbol,String}
end
Base.showerror(io::IO, e::ExistingMigrationException) = print(io, "Migration $(e.migration_name) already exists")

struct MigrationNotFoundException <: Exception
  migration_module::String
end
Base.showerror(io::IO, e::MigrationNotFoundException) = print(io, "Migration $(e.migration_module) can not be found")


"""
    newtable(migration_name::String, resource::String) :: String

Creates a new default migration file and persists it to disk in the configured migrations folder.
"""
function new_table(migration_name::String, resource::String) :: String
  mfn = migration_file_name(migration_name)

  ispath(mfn) && throw(ExistingMigrationException(migration_name))
  ispath(SearchLight.config.db_migrations_folder) || mkpath(SearchLight.config.db_migrations_folder)

  open(mfn, "w") do f
    write(f, SearchLight.Generator.FileTemplates.new_table_migration(migration_module_name(migration_name), resource))
  end

  @info "New table migration created at $(abspath(mfn))"

  mfn
end

const newtable = new_table


function relationship_table_name(r1::String, r2::String)::String
  names = String[string(r1), string(r2)] |> sort
  names = map(s -> Inflector.to_plural(s), names)

  join(names)
end


"""
    new_relationship_table(migration_name::String,  r1::String, r2::String) :: String

Creates a new relationship migration file and persists it to disk in the configured migrations folder.
"""
function new_relationship_table(migration_name::String, r1::String, r2::String) :: String
  mfn = migration_file_name(migration_name)
  r1 = Inflector.to_plural(r1)
  r2 = Inflector.to_plural(r2)

  ispath(mfn) && throw(ExistingMigrationException(migration_name))
  ispath(SearchLight.config.db_migrations_folder) || mkpath(SearchLight.config.db_migrations_folder)

  open(mfn, "w") do f
    write(f, SearchLight.Generator.FileTemplates.new_relationship_table_migration(migration_module_name(migration_name), relationship_table_name(r1, r2), r1, r2))
  end

  @info "New relationship table migration created at $(abspath(mfn))"

  mfn
end


function validname(migration_name::String)
  migration_name = replace(migration_name, " " => "_")
end


"""
    new(migration_name::String) :: String

Creates a new migration file and returns the path to it.
"""
function new(migration_name::String) :: String
  migration_name = validname(migration_name)
  mfn = migration_file_name(migration_name)

  ispath(mfn) && throw(ExistingMigrationException(migration_name))
  ispath(SearchLight.config.db_migrations_folder) || mkpath(SearchLight.config.db_migrations_folder)

  open(mfn, "w") do f
    write(f, SearchLight.Generator.FileTemplates.newmigration(migration_module_name(migration_name)))
  end

  @info "New migration created at $(abspath(mfn))"

  mfn
end


"""
    migration_hash() :: String

Computes a unique hash for a migration identifier.
"""
function migration_hash() :: String
  m = match(r"(\d*)-(\d*)-(\d*)T(\d*):(\d*):(\d*)\.(\d*)", "$(Dates.unix2datetime(time()))")

  rpad(join(m.captures), 16, "0")[1:16]
end


"""
    migration_file_name(migration_name::String) :: String
    migration_file_name(cmd_args::Dict{String,Any}, config::Configuration.Settings) :: String

Computes the name of a new migration file.
"""
function migration_file_name(migration_name::String) :: String
  joinpath(SearchLight.config.db_migrations_folder, migration_hash() * "_" * migration_name * ".jl")
end
function migration_file_name(cmd_args::Dict{String,Any}, config::SearchLight.Configuration.Settings) :: String
  joinpath(config.db_migrations_folder, migration_hash() * "_" * cmd_args["migration:new"] * ".jl")
end


"""
    migration_module_name(underscored_migration_name::String) :: String

Computes the name of the module of the migration based on the input from the user (migration name).
"""
function migration_module_name(underscored_migration_name::String) :: String
  mapreduce( x -> uppercasefirst(x), *, split(replace(underscored_migration_name, ".jl"=>""), "_") )
end


"""
    last_up(; force = false) :: Nothing

Migrates up the last migration. If `force` is `true`, the migration will be executed even if it's already up.
"""
function last_up(; force = false, context = @__MODULE__) :: Nothing
  run_migration(last_migration(), :up; force, context)
end
const up = last_up
const lastup = last_up


"""
    last_down() :: Nothing

Migrates down the last migration. If `force` is `true`, the migration will be executed even if it's already down.
"""
function last_down(; force = false, context = @__MODULE__) :: Nothing
  run_migration(last_migration(), :down; force, context)
end
const down = last_down
const lastdown = last_down


"""
    up(migration_module_name::String; force::Bool = false) :: Nothing
    up_by_module_name(migration_module_name::String; force::Bool = false) :: Nothing

Runs up the migration corresponding to `migration_module_name`.
"""
function up(migration_module_name::String; force::Bool = false, context::Module = @__MODULE__) :: Nothing
  migration = migration_by_module_name(migration_module_name)
  migration !== nothing ?
    run_migration(migration, :up; force, context) :
    throw(MigrationNotFoundException(migration_module_name))
end
function up_by_module_name(migration_module_name::Union{String,Symbol,Module}; force::Bool = false, context::Module = @__MODULE__) :: Nothing
  up(migration_module_name |> string; force, context)
end


"""
    down(migration_module_name::String; force::Bool = false) :: Nothing
    down_by_module_name(migration_module_name::String; force::Bool = false) :: Nothing

Runs down the migration corresponding to `migration_module_name`.
"""
function down(migration_module_name::String; force::Bool = false, context::Module = @__MODULE__) :: Nothing
  migration = migration_by_module_name(migration_module_name)
  migration !== nothing ?
    run_migration(migration, :down; force, context) :
    throw(MigrationNotFoundException(migration_module_name))
end
function down_by_module_name(migration_module_name::Union{String,Symbol,Module}; force::Bool = false, context::Module = @__MODULE__) :: Nothing
  down(migration_module_name |> string; force, context)
end


"""
    migration_by_module_name(migration_module_name::String) :: Union{Nothing,DatabaseMigration}

Computes the migration that corresponds to `migration_module_name`.
"""
function migration_by_module_name(migration_module_name::String) :: Union{Nothing,DatabaseMigration}
  ids, migrations = all_migrations()

  for id in ids
    migration = migrations[id]
    if migration.migration_module_name == migration_module_name
      return migration
    end
  end

  nothing
end


"""
    all_migrations() :: Tuple{Vector{String},Dict{String,DatabaseMigration}}

Returns the list of all the migrations.
"""
function all_migrations(; reversed = false) :: Tuple{Vector{String},Dict{String,DatabaseMigration}}
  sortf = reversed ? reverse! : identity
  migrations = String[]
  migrations_files = Dict{String,DatabaseMigration}()

  if ! isdir(SearchLight.config.db_migrations_folder)
    @warn "Migrations folder $(SearchLight.config.db_migrations_folder) does not exist."
  else
    for f in readdir(SearchLight.config.db_migrations_folder)
      if occursin(r"\d{16,17}_.*\.jl", f)
        parts = map(x -> String(x), split(f, "_", limit = 2))
        push!(migrations, parts[1])
        migrations_files[parts[1]] = DatabaseMigration(parts[1], f, migration_module_name(parts[2]))
      end
    end
  end

  sort!(migrations) |> sortf, migrations_files
end

const all = all_migrations


"""
    last_migration() :: DatabaseMigration

Returns the last created migration.
"""
function last_migration() :: DatabaseMigration
  migrations, migrations_files = all_migrations()
  migrations_files[migrations[end]]
end

const last = last_migration


"""
    run_migration(migration::DatabaseMigration, direction::Symbol; force = false) :: Nothing

Runs `migration` in up or down, per `directon`. If `force` is true, the migration is run regardless of its current status (already `up` or `down`).
"""
function run_migration(migration::DatabaseMigration, direction::Symbol = :up; force::Bool = false, context::Module = @__MODULE__) :: Nothing
  direction in (:up, :down) || throw(ArgumentError("Invalid direction: $direction. Must be :up or :down."))

  if ! force
    if  ( direction == :up    && in(migration.migration_hash, upped_migrations()) ) ||
        ( direction == :down  && in(migration.migration_hash, downed_migrations()) )
      @warn "Skipping, migration is already $direction"

      return
    end
  end

  try
    m = if isdefined(context, Symbol(migration.migration_module_name)) && SearchLight.Configuration.env() != "dev" # always include in dev to pick up changes -- otherwise reuse
      getfield(context, Symbol(migration.migration_module_name))
    else
      Base.include(context, abspath(joinpath(SearchLight.config.db_migrations_folder, migration.migration_file_name)))::Module
    end

    if in(:disabled, names(m, all = true)) && m.disabled && ! force
      @warn "Skipping, migration is disabled"

      return
    end

    Base.invokelatest(() -> getfield(m, direction)())

    store_migration_status(migration, direction, force = force)

    @info "Executed migration $(migration.migration_module_name) $(direction)"
  catch ex
    @error "Failed executing migration $(migration.migration_module_name) $(direction)"

    rethrow(ex)
  end

  nothing
end

"""
    run_migration(migration_name::AbstractString, direction::Symbol; force = false) :: Nothing

Runs the migration corresponding to `migration_name` in `direction`.
If `force` is true, the migration is run regardless of its current status (already `up` or `down`).

##Arguments
- `migration_name::AbstractString`: The migration module name.
- `direction::Symbol`: The direction of the migration. Must be `:up` or `:down`.
- `force::Bool`: If `true`, the migration is run regardless of its current status (already `up` or `down).
"""
function run_migration(migration_name::AbstractString, direction::Symbol = :up; force::Bool = false, context::Module = @__MODULE__) :: Nothing
  migration = migration_by_module_name(migration_name)
  migration !== nothing ?
    run_migration(migration, direction; force, context) :
    throw(MigrationNotFoundException(migration_name))
end


"""
    store_migration_status(migration::DatabaseMigration, direction::Symbol) :: Nothing

Persists the `direction` of the `migration` into the database.
"""
function store_migration_status(migration::DatabaseMigration, direction::Symbol; force = false) :: Nothing
  try
    if direction == :up
      SearchLight.query("INSERT INTO $(SearchLight.config.db_migrations_table_name) VALUES ('$(migration.migration_hash)')")
    else
      SearchLight.query("DELETE FROM $(SearchLight.config.db_migrations_table_name) WHERE version = ('$(migration.migration_hash)')")
    end
  catch ex
    @error ex

    force || rethrow(ex)
  end

  nothing
end


"""
    upped_migrations() :: Vector{String}

List of all migrations that are `up`.
"""
function upped_migrations() :: Vector{String}
  result = SearchLight.query("SELECT version FROM $(SearchLight.config.db_migrations_table_name) ORDER BY version DESC")

  if DataFrames.nrow(result) > 0
    String[string(x) for x = result[!, :version]]
  else
    String[]
  end
end


"""
    downed_migrations() :: Vector{String}

List of all migrations that are `down`.
"""
function downed_migrations() :: Vector{String}
  upped = upped_migrations()
  filter(m -> ! in(m, upped), all_migrations()[1])
end


"""
    status() :: Nothing

Prints a table that displays the `direction` of each migration.
"""
function status() :: Nothing
  migrations, migrations_files = all_migrations()
  up_migrations = upped_migrations()
  arr_output = []

  for m in migrations
    sts = something(findfirst(isequal(m), up_migrations), 0) > 0 ? :up : :down
    push!(arr_output, [migrations_files[m].migration_module_name * ": " * uppercase(string(sts)); migrations_files[m].migration_file_name])
  end

  Millboard.table(arr_output, colnames = ["Module name & status \nFile name "], rownames = []) |> println

  nothing
end


"""
    all_with_status() :: Tuple{Vector{String},Dict{String,Dict{Symbol,Any}}}

Returns a list of all the migrations and their status.
"""
function all_with_status(; reversed = false) :: Tuple{Vector{String},Dict{String,Dict{Symbol,Any}}}
  migrations, migrations_files = all_migrations(; reversed)
  up_migrations = upped_migrations()
  indexes = String[]
  result = Dict{String,Dict{Symbol,Any}}()

  for m in migrations
    status = something(findfirst(isequal(m), up_migrations), 0) > 0 ? :up : :down
    push!(indexes, migrations_files[m].migration_hash)
    result[migrations_files[m].migration_hash] = Dict(
      :migration => DatabaseMigration(migrations_files[m].migration_hash, migrations_files[m].migration_file_name, migrations_files[m].migration_module_name),
      :status => status
    )
  end

  indexes, result
end


"""
    all_down!!() :: Nothing

Runs all migrations `down`.
"""
function all_down!!(; confirm::Bool = true, context = @__MODULE__) :: Nothing
  if confirm
    printstyled("!!!WARNING!!! This will run down all the migrations, potentially leading to irrecuperable data loss!
                  You have 10 seconds to cancel this. ", color = :yellow)
    sleep(5)
    printstyled("Running down all the migrations in 5 seconds. ", color = :yellow)
    sleep(5)
  end

  i, m = all_with_status(; reversed = true)
  for v_hash in i
    v = m[v_hash]
    if v[:status] == :up
      mm = v[:migration]
      down_by_module_name(mm.migration_module_name; context)
    end
  end

  nothing
end
const alldown! = all_down!!


"""
    all_up!!() :: Nothing

Runs all migrations `up`.
"""
function all_up!!(; context = @__MODULE__) :: Nothing
  i, m = all_with_status()
  for v_hash in i
    v = m[v_hash]
    if v[:status] == :down
      mm = v[:migration]
      up_by_module_name(mm.migration_module_name; context)
    end
  end

  nothing
end
const allup = all_up!!


function create_table end


function column end


function column(def::Pair, args...; kwargs...)
  column(def[1], def[2], args...; kwargs...)
end


function columns(cols::Vector{Pair{Symbol,Symbol}})
  result = String[]
  for ct in cols
    push!(result, column(ct...))
  end

  result
end


function column_id end
const primary_key = column_id
const pk = column_id


"""
    add_index(table_name, column_name; name = "", unique = false) :: Nothing

Creates a database index on the column `column_name` of the table `table_name`. The method is provided by the
database adapter.

An index lets the database find the rows that match a value of the indexed column without reading the whole
table. It adds no column and does not change query results. The database updates it on every insert, update and
delete, so add indexes for the columns you filter, join or sort on, not for every column.

The index is named `name`, or `SearchLight.index_name(table_name, column_name)` when no name is given. With
`unique = true` the database also rejects rows that repeat a value already present in the column.

# Examples
```julia
julia> add_index(:books, :author)
[ Info: CREATE  INDEX books__idx_author ON books (author)

julia> add_index(:books, :title, unique = true)
[ Info: CREATE UNIQUE INDEX books__idx_title ON books (title)
```
"""
function add_index end


function add_indexes(indexes::Vector{Pair{Symbol,Symbol}})
  for i in indexes
    add_index(i...)
  end
end
function add_indexes(table_name::Union{Symbol,String}, indexes::Vector{Symbol})
  for i in indexes
    add_index(table_name, i)
  end
end
function add_indexes(table_name::Union{Symbol,String}, indexes...)
  add_indexes(table_name, [indexes...])
end
const add_indices = add_indexes


function add_column end


function add_columns(table_name::Symbol, cols::Vector{Pair{Symbol,Symbol}})
  for c in cols
    add_column(table_name, c[1], c[2])
  end
end
function add_columns(cols::Vector{Tuple{Symbol,Symbol,Symbol}})
  for c in cols
    add_column(c[1], c[2], c[3])
  end
end


function drop_table end


function remove_column end


function remove_columns(cols::Vector{Pair{Symbol,Symbol}})
  for c in cols
    remove_column(c...)
  end
end
function remove_columns(table_name::Symbol, cols::Vector{Symbol})
  for c in cols
    remove_column(table_name, c)
  end
end

function remove_index! end

function remove_index(table_name::Union{String,Symbol}, column_name::Union{String,Symbol})
  SearchLight.Migration.remove_index!(table_name, SearchLight.index_name(table_name, column_name))
end


function remove_indexes(indexes::Vector{Pair{Symbol,Symbol}})
  for i in indexes
    remove_index(i...)
  end
end
function remove_indexes(table_name::Union{Symbol,String}, indexes::Vector{Symbol})
  for i in indexes
    remove_index(table_name, i)
  end
end
const remove_indices = remove_indexes


function create_sequence end


function constraint end


function nextval end


function column_id_sequence end


function remove_sequence end
const drop_sequence = remove_sequence


function create_migrations_table end
const init = create_migrations_table

end

const Migrations = Migration
