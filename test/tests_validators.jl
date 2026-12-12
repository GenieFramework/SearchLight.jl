@testset "Validators" begin

  @safetestset "is_unique" begin
    using SearchLight, SearchLight.Validation, SearchLightSQLite
    import SearchLight.Migrations: create_table, column, primary_key
    import SearchLight.Validation: Validators

    Base.@kwdef mutable struct Fruit <: AbstractModel
      id::DbId = DbId()
      name::String = ""
      colour::String = ""
    end

    Validation.validator(::Type{Fruit}) = ModelValidator([ValidationRule(:name, Validators.is_unique)])

    mktempdir() do dir
      SearchLight.connect(Dict("database" => joinpath(dir, "validators.sqlite"), "adapter" => "SQLite"))

      try
        create_table(:fruits) do
          [
            primary_key()
            column(:name, :string)
            column(:colour, :string)
          ]
        end

        apple = save!(Fruit(name = "apple", colour = "red"))
        pear = save!(Fruit(name = "pear", colour = "green"))

        @test ! Validation.haserrors(Validation.validate(Fruit(name = "plum")))
        @test Validation.haserrors(Validation.validate(Fruit(name = "apple")))
        @test_throws SearchLight.Exceptions.InvalidModelException save!(Fruit(name = "apple"))

        apple.colour = "yellow"
        @test ! Validation.haserrors(Validation.validate(apple))

        pear.name = "apple"
        errors = Validation.validate(pear).errors
        @test length(errors) == 1
        @test errors[1].field == :name
        @test errors[1].error_type == :is_unique
        @test_throws SearchLight.Exceptions.InvalidModelException save!(pear)
      finally
        SearchLight.disconnect()
      end
    end
  end;

  @safetestset "is_unique in the generated validator" begin
    using SearchLight, SearchLight.Validation, SearchLightSQLite
    import SearchLight.Migrations: create_table, column, primary_key

    include_string(@__MODULE__, SearchLight.Generator.FileTemplates.newvalidator("Berry"))

    Base.@kwdef mutable struct Berry <: AbstractModel
      id::DbId = DbId()
      name::String = ""
    end

    Validation.validator(::Type{Berry}) = ModelValidator([ValidationRule(:name, BerriesValidator.is_unique)])

    mktempdir() do dir
      SearchLight.connect(Dict("database" => joinpath(dir, "validators.sqlite"), "adapter" => "SQLite"))

      try
        create_table(:berries) do
          [
            primary_key()
            column(:name, :string)
          ]
        end

        currant = save!(Berry(name = "currant"))
        sloe = save!(Berry(name = "sloe"))

        @test Validation.haserrors(Validation.validate(Berry(name = "currant")))
        @test ! Validation.haserrors(Validation.validate(currant))

        sloe.name = "currant"
        @test Validation.haserrors(Validation.validate(sloe))
      finally
        SearchLight.disconnect()
      end
    end
  end;

end;
