@testset "Models without a default constructor" begin

  @safetestset "to_model reports the missing default constructor" begin
    using SearchLight
    import SearchLight.Exceptions: MissingDefaultConstructorException

    Base.@kwdef mutable struct Interval <: AbstractModel
      id::DbId = DbId()
      node_id::Int
      label::String = ""
    end

    mutable struct Marker <: AbstractModel
      id::DbId
      label::String
    end

    Base.@kwdef mutable struct Note <: AbstractModel
      id::DbId = DbId()
      label::String = ""
    end

    mutable struct Broken <: AbstractModel
      id::DbId
      label::String
    end
    Broken() = error("constructor failed")

    df = SearchLight.DataFrames.DataFrame(id = [1], node_id = [2], label = ["a"])

    for model in (Interval, Marker)
      ex = try
        SearchLight.to_model(model, df)
      catch ex
        ex
      end

      @test ex isa MissingDefaultConstructorException
      @test ex.model === model
      @test occursin("$model()", sprint(showerror, ex))
    end

    @test occursin("node_id", sprint(showerror, MissingDefaultConstructorException(Interval, UndefKeywordError(:node_id))))

    note = SearchLight.to_model(Note, df)
    @test note.id == DbId(1)
    @test note.label == "a"

    @test_throws ErrorException SearchLight.to_model(Broken, df)
  end;

end;
