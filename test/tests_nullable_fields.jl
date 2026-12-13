@testset "Nullable fields" begin

  @safetestset "rows are loaded into fields that default to nothing or missing" begin
    using SearchLight, SearchLight.DataFrames

    Base.@kwdef mutable struct House <: AbstractModel
      id::DbId = DbId()
      street::String = "Random street"
      size::Float32 = 100.0
      rooms::Union{Int,Nothing} = nothing
      floors::Union{Missing,Int} = missing
      area::Union{Float64,Nothing,Missing} = nothing
      garages::Union{Int,Nothing} = 1
    end

    df = DataFrame(
      id = [1, 2],
      street = ["Barcelona 2", "Barcelona 3"],
      size = [400.0, 400.0],
      rooms = [missing, 4],
      floors = [missing, 2],
      area = [missing, 120],
      garages = [missing, 3]
    )

    empty_house = SearchLight.to_model(House, df[1, :])

    @test empty_house.id == DbId(1)
    @test empty_house.street == "Barcelona 2"
    @test empty_house.rooms === nothing
    @test empty_house.floors === missing
    @test empty_house.area === nothing
    @test empty_house.garages === 1

    house = SearchLight.to_model(House, df[2, :])

    @test house.id == DbId(2)
    @test house.street == "Barcelona 3"
    @test house.size === Float32(400)
    @test house.rooms === 4
    @test house.floors === 2
    @test house.area === 120.0
    @test house.garages === 3
  end;

end;
