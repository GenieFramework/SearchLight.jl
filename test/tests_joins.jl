module JoinsFixtures

using SearchLight

Base.@kwdef mutable struct User <: AbstractModel
  id::DbId = DbId()
  name::String = ""
end

Base.@kwdef mutable struct Comment <: AbstractModel
  id::DbId = DbId()
  user_id::DbId = DbId()
  body::String = ""
end

# Stands in for the database adapter, which renders the SELECT columns.
if ! hasmethod(SearchLight.column_data_to_column_name, Tuple{SQLColumn,Dict{Symbol,Any}})
  function SearchLight.column_data_to_column_name(column::SQLColumn, column_data::Dict{Symbol,Any})::String
    "$(SearchLight.to_fully_qualified(column_data[:column_name], column_data[:table_name])) AS $(isempty(column_data[:alias]) ? SearchLight.to_sql_column_name(column_data[:column_name], column_data[:table_name]) : column_data[:alias])"
  end
end

end

@testset "Joins" begin
  using SearchLight
  using .JoinsFixtures: User, Comment

  @testset "columns of the joined table keep their table" begin
    @test SearchLight.prepare_column_name(SQLColumn("users.name"), Comment) == "users.name AS users_name"
    @test SearchLight.prepare_column_name(SQLColumn("users.name AS author"), Comment) == "users.name AS author"
    @test SearchLight.prepare_column_name(SQLColumn(:name, table_name = "users"), Comment) == "users.name AS users_name"

    joins = SQLJoin[SQLJoin(User, [SQLOn(SQLColumn("comments.user_id"), SQLColumn("users.id"))], columns = [SQLColumn("users.name")])]
    @test SearchLight.to_select_part(Comment, [SQLColumn("id"), SQLColumn("body")], joins) ==
            "SELECT comments.id AS comments_id, comments.body AS comments_body, users.name AS users_name"

    @test SearchLight.to_fully_qualified(Comment, SQLColumn("users.name")) == "users.name"
  end

  @testset "columns without a table default to the model's table" begin
    @test SearchLight.prepare_column_name(SQLColumn("body"), Comment) == "comments.body AS comments_body"
    @test SearchLight.prepare_column_name(SQLColumn("body AS text"), Comment) == "comments.body AS text"
    @test SearchLight.prepare_column_name(SQLColumn("comments.body"), Comment) == "comments.body AS comments_body"
    @test SearchLight.prepare_column_name(SQLColumn("count(*) AS total", raw = true), Comment) == "count(*) AS total"

    @test SearchLight.to_select_part(Comment, [SQLColumn("id"), SQLColumn("body")]) ==
            "SELECT comments.id AS comments_id, comments.body AS comments_body"

    @test SearchLight.to_fully_qualified(Comment, SQLColumn("body")) == "comments.body"
    @test SearchLight.to_fully_qualified(Comment, SQLColumn("random()", raw = true)) == "random()"
  end
end
