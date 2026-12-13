@testset "Serializables" begin

  @safetestset "serializables declared for one model type" begin
    using SearchLight, SearchLight.DataFrames

    Base.@kwdef mutable struct Session <: AbstractModel
      id::DbId = DbId()
      origin::String = ""
      metadata::Dict = Dict()
    end

    Base.@kwdef mutable struct Visit <: AbstractModel
      id::DbId = DbId()
      metadata::String = ""
    end

    SearchLight.Serializer.serializables(::Type{Session}) = [:metadata]

    session = Session(origin = "web", metadata = Dict("a" => 1))
    @test SearchLight.to_sqlinput(session, :metadata, session.metadata).value == "{\"a\":1}"
    @test SearchLight.to_sqlinput(session, :origin, session.origin).value == "web"

    loaded = SearchLight.to_model(Session, DataFrame(id = [1], origin = ["web"], metadata = ["{\"a\":1}"])[1, :])
    @test loaded.metadata == Dict("a" => 1)
    @test loaded.origin == "web"

    visit = SearchLight.to_model(Visit, DataFrame(id = [1], metadata = ["{\"a\":1}"])[1, :])
    @test visit.metadata == "{\"a\":1}"
    @test SearchLight.to_sqlinput(visit, :metadata, visit.metadata).value == "{\"a\":1}"
  end;

end;
