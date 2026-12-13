@testset "SQLWhereExpression" begin

  @safetestset "expressions without values" begin
    using SearchLight

    we = SQLWhereExpression("note IS NULL")
    @test we.sql_expression == "note IS NULL"
    @test isempty(we.values)
    @test we.condition == "AND"

    @test isempty(SQLWhereExpression("note IS NULL", SearchLight.SQLInput[]).values)
    @test isempty(SQLWhereExpression("note IS NULL", Any[]).values)
    @test SQLQuery(where = [SQLWhereExpression("note IS NULL")]).where[1] isa SQLWhereExpression
  end;

  @safetestset "expressions with values" begin
    using SearchLight

    we = SQLWhereExpression("id BETWEEN ? AND ?", [10, 20])
    @test we.sql_expression == "id BETWEEN ? AND ?"
    @test length(we.values) == 2
    @test we.values isa Vector{SearchLight.SQLInput}

    @test SQLWhereExpression("slug LIKE ?", "%julia?%").values[1].value == "%julia$(SearchLight.QUESTION_MARK_REPLACEMENT)%"
  end;

end;
