@testset "Count" begin

  @safetestset "count with keyword filters" begin
    using SearchLight

    Base.@kwdef mutable struct Widget <: AbstractModel
      id::DbId = DbId()
      name::String = ""
      color::String = ""
    end

    # Stand-in for the adapters' count, with their signature, recording the
    # query it is given
    queries = SQLQuery[]
    function SearchLight.count(m::Type{Widget}, q::SearchLight.SQLQuery = SearchLight.SQLQuery())::Int
      push!(queries, q)
      length(q.where)
    end

    @test SearchLight.count(Widget) == 0
    @test Base.count(Widget) == 0
    @test count(isodd, 1:5) == 3

    # Building the filters escapes column names, which needs an adapter;
    # with none loaded, names pass through unescaped
    if hasmethod(SearchLight.escape_column_name, Tuple{String})
      @test_skip SearchLight.count(Widget; name = "bolt") == 1
    else
      SearchLight.escape_column_name(c::String) = c

      @test SearchLight.count(Widget; name = "bolt", color = "red") == 2
      @test [(w.sql_expression, w.values[1].value) for w in queries[end].where] ==
              [("name = ?", "bolt"), ("color = ?", "red")]
      @test Base.count(Widget; name = "bolt") == 1

      Base.delete_method(which(SearchLight.escape_column_name, (String,)))
    end
  end;

end;
