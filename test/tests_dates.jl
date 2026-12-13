@testset "Dates" begin

  @safetestset "date and time fields are read back from text columns" begin
    using SearchLight
    using SearchLight: Dates, DataFrames

    Base.@kwdef mutable struct Customer <: AbstractModel
      id::DbId = DbId()
      name::String = ""
      created_on::Dates.Date = Dates.Date(2000, 1, 1)
      seen_at::Dates.DateTime = Dates.DateTime(2000, 1, 1)
      opens_at::Dates.Time = Dates.Time(0)
      left_at::Union{Nothing,Dates.DateTime} = nothing
    end

    df = DataFrames.DataFrame(customers_id = [1], customers_name = ["Ada"],
                              customers_created_on = ["2019-09-01"],
                              customers_seen_at = ["2019-09-01T10:11:12.500"],
                              customers_opens_at = ["08:30:00"], customers_left_at = ["2023-01-01T00:00:00"])
    customer = SearchLight.to_model(Customer, df)

    @test customer.name == "Ada"
    @test customer.created_on === Dates.Date(2019, 9, 1)
    @test customer.seen_at === Dates.DateTime(2019, 9, 1, 10, 11, 12, 500)
    @test customer.opens_at === Dates.Time(8, 30)
    @test customer.left_at === Dates.DateTime(2023, 1, 1)

    df = DataFrames.DataFrame(customers_id = [2], customers_created_on = [Dates.Date(2020, 2, 29)],
                              customers_seen_at = [Dates.DateTime(2020, 2, 29, 1, 2, 3)])
    customer = SearchLight.to_model(Customer, df)

    @test customer.created_on === Dates.Date(2020, 2, 29)
    @test customer.seen_at === Dates.DateTime(2020, 2, 29, 1, 2, 3)
    @test customer.left_at === nothing
  end;

end;
