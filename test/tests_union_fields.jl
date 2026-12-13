@testset "Union fields" begin

  @safetestset "Union fields are read back" begin
    using SearchLight
    using SearchLight: DataFrames

    Base.@kwdef mutable struct Widget <: AbstractModel
      id::DbId = DbId()
      name::String = ""
      note::Union{Nothing,String} = nothing
      quantity::Union{Nothing,Int} = nothing
      price::Union{Missing,Float64} = missing
      weight::Union{Nothing,Float64} = 1.5
      code::Union{Int,String} = 0
    end

    df = DataFrames.DataFrame(widgets_id = [1], widgets_name = ["bolt"], widgets_note = ["zinc"],
                              widgets_quantity = [3], widgets_price = [2], widgets_weight = [4], widgets_code = ["A7"])
    widget = SearchLight.to_model(Widget, df)

    @test widget.id == DbId(1)
    @test widget.name == "bolt"
    @test widget.note == "zinc"
    @test widget.quantity === 3
    @test widget.price === 2.0
    @test widget.weight === 4.0
    @test widget.code == "A7"

    df = DataFrames.DataFrame(widgets_id = [2], widgets_name = ["nut"], widgets_note = [missing],
                              widgets_quantity = [missing], widgets_price = [missing], widgets_weight = [missing], widgets_code = [7])
    widget = SearchLight.to_model(Widget, df)

    @test widget.name == "nut"
    @test widget.note === nothing
    @test widget.quantity === nothing
    @test widget.price === missing
    @test widget.weight === 1.5
    @test widget.code === 7

    df = DataFrames.DataFrame(widgets_id = [3], widgets_code = [2.0])

    @test SearchLight.to_model(Widget, df).code === 2
  end;

end;
