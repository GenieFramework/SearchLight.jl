@testset "Missing database adapter" begin

  @safetestset "Calling an adapter function without an adapter explains what to do" begin
    using SearchLight

    function errormessage(f)
      try
        f()
        ""
      catch ex
        sprint(showerror, ex)
      end
    end

    hint = "No SearchLight database adapter is loaded"

    for f in (() -> SearchLight.query("SELECT 1"),
              () -> SearchLight.connect(),
              () -> SearchLight.Migration.upped_migrations(),
              () -> SearchLight.Migration.status(),
              () -> SearchLight.Migration.create_migrations_table())
      @test_throws MethodError f()
      @test occursin(hint, errormessage(f))
      @test occursin("using SearchLightSQLite", errormessage(f))
      @test occursin("SearchLight.connect", errormessage(f))
    end

    @test occursin("`query`", errormessage(() -> SearchLight.query("SELECT 1")))
    VERSION >= v"1.9" && @test occursin("`query`", errormessage(() -> SearchLight.query("SELECT 1"; internal = true)))

    @test ! occursin(hint, errormessage(() -> SearchLight.Migration.up(1, 2, 3)))
    @test ! occursin(hint, errormessage(() -> SearchLight.Callbacks.on_find()))
    @test ! occursin(hint, errormessage(() -> sum()))
  end;

end
