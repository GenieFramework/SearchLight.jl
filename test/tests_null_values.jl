@testset "NULL values" begin

  @safetestset "missing is stored as NULL" begin
    using SearchLight

    Base.@kwdef mutable struct House <: AbstractModel
      id::DbId = DbId()
      street::String = ""
      rooms::Union{Int,Nothing,Missing} = nothing
    end

    @test string(SQLInput(missing)) == "NULL"
    @test string(SQLInput(missing)) == string(SQLInput(nothing))

    house = House(rooms = missing)
    @test string(SearchLight.to_sqlinput(house, :rooms, house.rooms)) == "NULL"

    house = House(rooms = nothing)
    @test string(SearchLight.to_sqlinput(house, :rooms, house.rooms)) == "NULL"

    @test string(SQLWhere(:rooms, missing).value) == "NULL"
  end;

end;
